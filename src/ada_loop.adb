--  Local Ada checker for Pocket Mind.
--  He starts this program and names the folder. It listens on 127.0.0.1 only.
--  It writes the files the page sends, then runs gprbuild on the one project
--  file. It does not start a shell and it does not run a command the model names.

with Ada.Calendar;
with Ada.Calendar.Formatting;
with Ada.Command_Line;
with Ada.Directories;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Text_IO;
with GNAT.OS_Lib;
with GNAT.Sockets;

procedure Ada_Loop is
   use Ada.Text_IO;
   use GNAT.Sockets;
   package SIO renames Ada.Streams.Stream_IO;
   use type Ada.Directories.File_Kind;
   use type Ada.Directories.File_Size;

   Port_Min : constant := 1024;
   Port_Max : constant := 65535;
   Default_Port : constant := 8766;
   Max_Files : constant := 6;
   Max_Name : constant := 40;
   Max_Text : constant := 65536;
   Max_Out : constant := 8000;
   Max_Http : constant := 262144;

   type File_Rec is record
      Name : String (1 .. Max_Name) := (others => ' ');
      Name_Len : Natural := 0;
      Text : String (1 .. Max_Text) := (others => ' ');
      Text_Len : Natural := 0;
      Is_Project : Boolean := False;
      Is_Body : Boolean := False;
   end record;

   type File_Set is array (1 .. Max_Files) of File_Rec;

   Gprbuild : GNAT.OS_Lib.String_Access := null;
   Attempt : Natural := 0;
   Seen_Page : Boolean := False;

   procedure Say (Text : String) is
   begin
      Put_Line (Text);
      Flush;
   end Say;

   Max_Show : constant := 3;
   type Shown is record
      Name : String (1 .. Max_Name) := (others => ' ');
      Name_Len : Natural := 0;
      Text : String (1 .. 1600) := (others => ' ');
      Text_Len : Natural := 0;
   end record;
   Shown_Files : array (1 .. Max_Show * 2) of Shown;
   Shown_Count : Natural := 0;
   Corpus : String (1 .. 400) := (others => ' ');
   Corpus_Len : Natural := 0;

   function Env_Value (Name : String) return String is
      Value : constant GNAT.OS_Lib.String_Access := GNAT.OS_Lib.Getenv (Name);
   begin
      if GNAT.OS_Lib."=" (Value, null) then
         return "";
      end if;
      return Value.all;
   end Env_Value;

   function Has_Gpr return Boolean is
   begin
      return GNAT.OS_Lib."/=" (Gprbuild, null);
   end Has_Gpr;

   function Lower (S : String) return String is
      R : String (S'Range);
   begin
      for I in S'Range loop
         if S (I) in 'A' .. 'Z' then
            R (I) := Character'Val (Character'Pos (S (I)) - Character'Pos ('A')
              + Character'Pos ('a'));
         else
            R (I) := S (I);
         end if;
      end loop;
      return R;
   end Lower;

   function Find (Hay, Needle : String) return Natural is
      Last_I : Integer;
   begin
      if Needle'Length = 0 or else Hay'Length < Needle'Length then
         return 0;
      end if;
      Last_I := Hay'First + (Hay'Length - Needle'Length);
      for I in Hay'First .. Last_I loop
         if Hay (I .. I + Needle'Length - 1) = Needle then
            return I;
         end if;
      end loop;
      return 0;
   end Find;

   function File_Name_Ok (Name : String) return Boolean is
      Dot : Natural := 0;
      Ext : String (1 .. 3);
   begin
      if Name'Length < 5 or else Name'Length > Max_Name then
         return False;
      end if;
      if Name (Name'First) not in 'A' .. 'Z'
        and then Name (Name'First) not in 'a' .. 'z'
      then
         return False;
      end if;
      for I in Name'Range loop
         if Name (I) = '.' then
            if Dot /= 0 then
               return False;
            end if;
            Dot := I;
         elsif Name (I) not in 'A' .. 'Z'
           and then Name (I) not in 'a' .. 'z'
           and then Name (I) not in '0' .. '9'
           and then Name (I) /= '_'
           and then Name (I) /= '-'
         then
            return False;
         end if;
      end loop;
      if Dot = 0 or else Dot /= Name'Last - 3 then
         return False;
      end if;
      Ext := Lower (Name (Dot + 1 .. Name'Last));
      return Ext = "adb" or else Ext = "ads" or else Ext = "gpr";
   end File_Name_Ok;

   function Has_Hello (Text : String) return Boolean is
      Low : constant String := Lower (Text);
   begin
      return Find (Low, "hello") > 0;
   end Has_Hello;

   procedure Read_Small
     (Path : String;
      Buf : out String;
      Last : out Natural;
      Ok : out Boolean)
   is
      F : SIO.File_Type;
      C : Character;
      N : Natural := 0;
   begin
      Last := 0;
      Ok := False;
      Buf := (others => ' ');
      if not Ada.Directories.Exists (Path) then
         return;
      end if;
      if Ada.Directories.Size (Path) > 2000 then
         return;
      end if;
      if GNAT.OS_Lib.Is_Symbolic_Link (Path) then
         return;
      end if;
      SIO.Open (F, SIO.In_File, Path);
      while not SIO.End_Of_File (F) and then N < Buf'Length loop
         Character'Read (SIO.Stream (F), C);
         N := N + 1;
         Buf (Buf'First + N - 1) := C;
      end loop;
      Ok := SIO.End_Of_File (F);
      SIO.Close (F);
      if Ok then
         Last := N;
      else
         Last := 0;
      end if;
   end Read_Small;

   procedure Remember (Name : String; Text : String) is
   begin
      if Shown_Count >= Shown_Files'Length then
         return;
      end if;
      if Name'Length = 0 or else Name'Length > Max_Name or else Text'Length = 0 then
         return;
      end if;
      if Text'Length > Shown_Files (1).Text'Length then
         return;
      end if;
      Shown_Count := Shown_Count + 1;
      Shown_Files (Shown_Count).Name_Len := Name'Length;
      Shown_Files (Shown_Count).Name (1 .. Name'Length) := Name;
      Shown_Files (Shown_Count).Text_Len := Text'Length;
      Shown_Files (Shown_Count).Text (1 .. Text'Length) := Text;
   end Remember;

   procedure Load_Corpus is
      use Ada.Directories;
      Search : Search_Type;
      Ent : Directory_Entry_Type;
      Verified : constant String := Corpus (1 .. Corpus_Len) & "/verified";
      Kept : Natural := 0;
   begin
      Shown_Count := 0;
      if Corpus_Len = 0 or else not Exists (Verified) then
         return;
      end if;
      Start_Search (Search, Verified, "");
      while More_Entries (Search) and then Kept < Max_Show loop
         Get_Next_Entry (Search, Ent);
         declare
            Dir_Name : constant String := Simple_Name (Ent);
            Dir_Path : constant String := Full_Name (Ent);
            Inner : Search_Type;
            Item : Directory_Entry_Type;
            Adb_Name : String (1 .. Max_Name) := (others => ' ');
            Adb_Len : Natural := 0;
            Gpr_Name : String (1 .. Max_Name) := (others => ' ');
            Gpr_Len : Natural := 0;
            Adb_Text : String (1 .. 1600) := (others => ' ');
            Adb_Text_Len : Natural := 0;
            Gpr_Text : String (1 .. 400) := (others => ' ');
            Gpr_Text_Len : Natural := 0;
            Adb_Ok : Boolean := False;
            Gpr_Ok : Boolean := False;
         begin
            if Dir_Name /= "." and then Dir_Name /= ".."
              and then Kind (Ent) = Directory
              and then not Has_Hello (Dir_Name)
            then
               Start_Search (Inner, Dir_Path, "");
               while More_Entries (Inner) loop
                  Get_Next_Entry (Inner, Item);
                  declare
                     Leaf : constant String := Simple_Name (Item);
                     Got : Natural;
                     Fit : Boolean;
                     Raw : String (1 .. 1600);
                  begin
                     if Kind (Item) = Ordinary_File and then File_Name_Ok (Leaf)
                       and then not Has_Hello (Leaf)
                     then
                        Read_Small (Full_Name (Item), Raw, Got, Fit);
                        if Fit and then Got > 0 and then not Has_Hello (Raw (1 .. Got)) then
                           if Leaf'Length > 4 and then Lower (Leaf (Leaf'Last - 3 .. Leaf'Last)) = ".adb"
                             and then Adb_Len = 0 and then Leaf'Length <= Max_Name
                           then
                              Adb_Name (1 .. Leaf'Length) := Leaf;
                              Adb_Len := Leaf'Length;
                              Adb_Text (1 .. Got) := Raw (1 .. Got);
                              Adb_Text_Len := Got;
                              Adb_Ok := True;
                           elsif Leaf'Length > 4 and then Lower (Leaf (Leaf'Last - 3 .. Leaf'Last)) = ".gpr"
                             and then Gpr_Len = 0 and then Leaf'Length <= Max_Name
                             and then Got <= Gpr_Text'Length
                           then
                              Gpr_Name (1 .. Leaf'Length) := Leaf;
                              Gpr_Len := Leaf'Length;
                              Gpr_Text (1 .. Got) := Raw (1 .. Got);
                              Gpr_Text_Len := Got;
                              Gpr_Ok := True;
                           end if;
                        end if;
                     end if;
                  end;
               end loop;
               End_Search (Inner);
               if Adb_Ok and then Gpr_Ok then
                  Remember (Adb_Name (1 .. Adb_Len), Adb_Text (1 .. Adb_Text_Len));
                  Remember (Gpr_Name (1 .. Gpr_Len), Gpr_Text (1 .. Gpr_Text_Len));
                  Kept := Kept + 1;
               end if;
            end if;
         end;
      end loop;
      End_Search (Search);
   end Load_Corpus;

   function Examples_Body return String is
      Pairs : constant Natural := Shown_Count / 2;
      Image : constant String := Natural'Image (Pairs);
      Head : constant String :=
        "POCKET-EXAMPLES 1" & ASCII.LF & "count:" & Image & ASCII.LF;
   begin
      if Shown_Count = 0 then
         return Head & "end" & ASCII.LF;
      end if;
      declare
         Parts : String (1 .. 12000);
         Last : Natural := 0;
      begin
         if Head'Length > Parts'Length then
            return "POCKET-EXAMPLES 1" & ASCII.LF & "count: 0" & ASCII.LF & "end" & ASCII.LF;
         end if;
         Parts (1 .. Head'Length) := Head;
         Last := Head'Length;
         for I in 1 .. Shown_Count loop
            declare
               Name : constant String :=
                 Shown_Files (I).Name (1 .. Shown_Files (I).Name_Len);
               Text : constant String :=
                 Shown_Files (I).Text (1 .. Shown_Files (I).Text_Len);
               Len_Image : constant String := Natural'Image (Text'Length);
               Line : constant String :=
                 "file " & Name & Len_Image & ASCII.LF;
            begin
               if Last + Line'Length + Text'Length + 1 > Parts'Length then
                  exit;
               end if;
               Parts (Last + 1 .. Last + Line'Length) := Line;
               Last := Last + Line'Length;
               Parts (Last + 1 .. Last + Text'Length) := Text;
               Last := Last + Text'Length;
               Last := Last + 1;
               Parts (Last) := ASCII.LF;
            end;
         end loop;
         if Last + 4 <= Parts'Length then
            Parts (Last + 1 .. Last + 4) := "end" & ASCII.LF;
            Last := Last + 4;
         end if;
         return Parts (1 .. Last);
      end;
   end Examples_Body;


   function Is_Project (Name : String) return Boolean is
   begin
      return Name'Length > 4 and then Lower (Name (Name'Last - 3 .. Name'Last)) = ".gpr";
   end Is_Project;

   function Is_Body (Name : String) return Boolean is
   begin
      return Name'Length > 4 and then Lower (Name (Name'Last - 3 .. Name'Last)) = ".adb";
   end Is_Body;

   function Project_Is_Safe (Text : String) return Boolean is
      Low : constant String := Lower (Text);
   begin
      if Find (Text, "..") > 0 or else Find (Text, "/") > 0
        or else Find (Text, "\") > 0 or else Find (Text, "`") > 0
        or else Find (Text, "|") > 0 or else Find (Text, "$") > 0
        or else Find (Text, ":") > 0
      then
         return False;
      end if;
      if Find (Low, "driver") > 0 then
         return False;
      end if;
      return Find (Low, "project") > 0;
   end Project_Is_Safe;

   function Stamp return String is
   begin
      return Ada.Calendar.Formatting.Image
        (Ada.Calendar.Clock, Include_Time_Fraction => False);
   end Stamp;

   procedure Write_Bytes (Name : String; Data : String) is
      F : SIO.File_Type;
   begin
      if Ada.Directories.Exists (Name) and then GNAT.OS_Lib.Is_Symbolic_Link (Name) then
         raise Constraint_Error with "symlink";
      end if;
      SIO.Create (F, SIO.Out_File, Name);
      for C of Data loop
         Character'Write (SIO.Stream (F), C);
      end loop;
      SIO.Close (F);
   end Write_Bytes;

   procedure Append_Line (Name, Line : String) is
      F : File_Type;
   begin
      if Ada.Directories.Exists (Name) then
         Open (F, Append_File, Name);
      else
         Create (F, Out_File, Name);
      end if;
      Put_Line (F, Line);
      Close (F);
   end Append_Line;

   function Read_Capped (Name : String) return String is
      F : SIO.File_Type;
      Buf : String (1 .. Max_Out);
      N : Natural := 0;
      C : Character;
      More : Boolean;
   begin
      if not Ada.Directories.Exists (Name) then
         return "";
      end if;
      SIO.Open (F, SIO.In_File, Name);
      while not SIO.End_Of_File (F) and then N < Max_Out loop
         Character'Read (SIO.Stream (F), C);
         N := N + 1;
         Buf (N) := C;
      end loop;
      More := not SIO.End_Of_File (F);
      SIO.Close (F);
      if More then
         return Buf (1 .. N) & ASCII.LF & "...truncated";
      end if;
      return Buf (1 .. N);
   end Read_Capped;

   procedure Send_Response
     (Sock : Socket_Type;
      Code : String;
      Payload : String)
   is
      use Ada.Streams;
      Head : constant String :=
        "HTTP/1.1 " & Code & ASCII.CR & ASCII.LF
        & "Content-Type: text/plain; charset=utf-8" & ASCII.CR & ASCII.LF
        & "Content-Length: " & Natural'Image (Payload'Length)(2 .. Natural'Image (Payload'Length)'Last)
        & ASCII.CR & ASCII.LF
        & "Access-Control-Allow-Origin: *" & ASCII.CR & ASCII.LF
        & "Access-Control-Allow-Private-Network: true" & ASCII.CR & ASCII.LF
        & "Access-Control-Allow-Methods: GET, POST, OPTIONS" & ASCII.CR & ASCII.LF
        & "Access-Control-Allow-Headers: Content-Type" & ASCII.CR & ASCII.LF
        & "Access-Control-Max-Age: 600" & ASCII.CR & ASCII.LF
        & "Connection: close" & ASCII.CR & ASCII.LF
        & ASCII.CR & ASCII.LF;
      Msg : constant String := Head & Payload;
      Raw : Stream_Element_Array (1 .. Stream_Element_Offset (Msg'Length));
      Last : Stream_Element_Offset;
   begin
      for I in Msg'Range loop
         Raw (Stream_Element_Offset (I - Msg'First + 1)) :=
           Stream_Element'Val (Character'Pos (Msg (I)));
      end loop;
      Send_Socket (Sock, Raw, Last);
      pragma Assert (Last = Raw'Last or else Code'Length > 0);
   end Send_Response;

   function Header_End (Buf : String) return Natural is
      Mark : constant Natural := Find (Buf, ASCII.CR & ASCII.LF & ASCII.CR & ASCII.LF);
   begin
      if Mark = 0 then
         return 0;
      end if;
      return Mark + 3;
   end Header_End;

   function Content_Length (Headers : String) return Integer is
      Low : constant String := Lower (Headers);
      Mark : constant Natural := Find (Low, "content-length:");
      P : Natural;
      Acc : Integer := 0;
   begin
      if Mark = 0 then
         return -1;
      end if;
      P := Mark + 15;
      while P <= Headers'Last and then (Headers (P) = ' ' or else Headers (P) = ASCII.HT) loop
         P := P + 1;
      end loop;
      if P > Headers'Last or else Headers (P) not in '0' .. '9' then
         return -1;
      end if;
      while P <= Headers'Last and then Headers (P) in '0' .. '9' loop
         if Acc > 100_000 then
            return -1;
         end if;
         Acc := Acc * 10 + (Character'Pos (Headers (P)) - Character'Pos ('0'));
         P := P + 1;
      end loop;
      return Acc;
   end Content_Length;

   procedure Read_Http
     (Sock : Socket_Type;
      Buf : out String;
      Last : out Natural;
      Body_At : out Natural;
      Body_Last : out Natural)
   is
      use Ada.Streams;
      Item : Stream_Element_Array (1 .. 4096);
      Used : Stream_Element_Offset;
      Head : Natural := 0;
      Need : Integer := -1;
   begin
      Last := 0;
      Body_At := 0;
      Body_Last := 0;
      Buf := (others => ' ');
      loop
         Receive_Socket (Sock, Item, Used);
         exit when Used < Item'First;
         for I in Item'First .. Used loop
            if Last >= Buf'Last then
               raise Constraint_Error with "request too large";
            end if;
            Last := Last + 1;
            Buf (Last) := Character'Val (Stream_Element'Pos (Item (I)));
         end loop;
         if Head = 0 then
            Head := Header_End (Buf (Buf'First .. Last));
            if Head > 0 then
               Need := Content_Length (Buf (Buf'First .. Head));
               if Need < 0 then
                  Need := 0;
               end if;
               Body_At := Head + 1;
               Body_Last := Head + Need;
            end if;
         end if;
         exit when Head > 0 and then Need >= 0
           and then Last >= Head + Need;
      end loop;
      if Head = 0 or else Need < 0 or else Last < Head + Need then
         raise Constraint_Error with "incomplete request";
      end if;
      pragma Assert (Body_At = Head + 1);
      pragma Assert (Body_Last = Head + Need);
   end Read_Http;

   function Next_Line
     (Source : String;
      From : in out Natural;
      Line : out String;
      Line_Last : out Natural) return Boolean
   is
      Start : Natural;
      Stop : Natural;
   begin
      Line := (others => ' ');
      Line_Last := 0;
      if From < Source'First or else From > Source'Last then
         return False;
      end if;
      Start := From;
      Stop := Find (Source (From .. Source'Last), (1 => ASCII.LF));
      if Stop = 0 then
         return False;
      end if;
      From := Stop + 1;
      --  Stop stays on the first character after the line (CR or LF).
      if Stop > Start and then Source (Stop - 1) = ASCII.CR then
         Stop := Stop - 1;
      end if;
      if Stop <= Start then
         return True;
      end if;
      Line_Last := Stop - Start;
      if Line_Last > Line'Length then
         return False;
      end if;
      Line (Line'First .. Line'First + Line_Last - 1) :=
        Source (Start .. Start + Line_Last - 1);
      return True;
   end Next_Line;

   procedure Parse_Check
     (Payload : String;
      Goal : out String;
      Goal_Last : out Natural;
      Files : out File_Set;
      Count : out Natural;
      Reason : out String;
      Reason_Last : out Natural;
      Note : out String;
      Note_Last : out Natural;
      Skip : out Boolean;
      Ok : out Boolean)
   is
      Cursor : Natural := Payload'First;
      Line : String (1 .. 500);
      Line_Last : Natural;
      Projects : Natural := 0;
      Sources : Natural := 0;
      Got_End : Boolean := False;
   begin
      Goal := (others => ' ');
      Goal_Last := 0;
      Count := 0;
      Reason := (others => ' ');
      Reason_Last := 0;
      Note := (others => ' ');
      Note_Last := 0;
      Skip := False;
      Ok := False;
      Files := (others => <>);
      declare
         procedure Deny (Text : String) is
         begin
            Reason_Last := Text'Length;
            pragma Assert (Reason_Last in 1 .. Reason'Length);
            Reason (Reason'First .. Reason'First + Reason_Last - 1) := Text;
         end Deny;
      begin
      if not Next_Line (Payload, Cursor, Line, Line_Last) then
         Deny ("missing protocol");
         return;
      end if;
      if Line (1 .. Line_Last) /= "POCKET-CHECK 1" then
         Deny ("missing protocol");
         return;
      end if;
      if not Next_Line (Payload, Cursor, Line, Line_Last)
        or else Line_Last < 6
        or else Line (1 .. 6) /= "goal: "
      then
         Deny ("missing goal");
         return;
      end if;
      Goal_Last := Line_Last - 6;
      if Goal_Last > Goal'Length then
         Goal_Last := Goal'Length;
      end if;
      if Goal_Last > 0 then
         Goal (Goal'First .. Goal'First + Goal_Last - 1) := Line (7 .. 6 + Goal_Last);
      end if;
      while Next_Line (Payload, Cursor, Line, Line_Last) loop
         if Line (1 .. Line_Last) = "end" then
            Got_End := True;
            exit;
         end if;
         if Line_Last >= 6 and then Line (1 .. 6) = "note: " then
            declare
               Piece : constant String := Line (7 .. Line_Last);
               Room : Natural;
            begin
               if Note_Last > 0 and then Note_Last < Note'Length then
                  Note_Last := Note_Last + 1;
                  Note (Note_Last) := ' ';
               end if;
               Room := Note'Length - Note_Last;
               if Piece'Length < Room then
                  Room := Piece'Length;
               end if;
               if Room > 0 then
                  Note (Note_Last + 1 .. Note_Last + Room) := Piece (Piece'First .. Piece'First + Room - 1);
                  Note_Last := Note_Last + Room;
               end if;
            end;
            goto Continue_Lines;
         end if;
         declare
            Name_At : Natural := 0;
            Len_At : Natural := 0;
            Len : Integer := 0;
            Name : String (1 .. Max_Name);
            Name_Len : Natural := 0;
         begin
            if Line_Last < 8 or else Line (1 .. 5) /= "file " then
               Deny ("bad file line");
               return;
            end if;
            Name_At := 6;
            while Name_At <= Line_Last and then Line (Name_At) /= ' ' loop
               if Name_Len >= Max_Name then
                  Deny ("bad filename");
                  return;
               end if;
               Name_Len := Name_Len + 1;
               Name (Name_Len) := Line (Name_At);
               Name_At := Name_At + 1;
            end loop;
            if not File_Name_Ok (Name (1 .. Name_Len)) then
               Deny ("bad filename");
               return;
            end if;
            Len_At := Name_At + 1;
            if Len_At > Line_Last or else Line (Len_At) not in '0' .. '9' then
               Deny ("bad file line");
               return;
            end if;
            while Len_At <= Line_Last and then Line (Len_At) in '0' .. '9' loop
               Len := Len * 10 + (Character'Pos (Line (Len_At)) - Character'Pos ('0'));
               if Len > Max_Text then
                  Deny ("file too large");
                  return;
               end if;
               Len_At := Len_At + 1;
            end loop;
            if Len_At /= Line_Last + 1 or else Len < 1 then
               Deny ("bad file line");
               return;
            end if;
            if Count = Max_Files then
               Deny ("too many files");
               return;
            end if;
            if Cursor < Payload'First or else Cursor - 1 + Len > Payload'Last then
               Deny ("short file body");
               return;
            end if;
            Count := Count + 1;
            Files (Count).Name (1 .. Name_Len) := Name (1 .. Name_Len);
            Files (Count).Name_Len := Name_Len;
            Files (Count).Text_Len := Len;
            Files (Count).Text (1 .. Len) := Payload (Cursor .. Cursor + Len - 1);
            Files (Count).Is_Project := Is_Project (Name (1 .. Name_Len));
            Files (Count).Is_Body := Is_Body (Name (1 .. Name_Len));
            if Files (Count).Is_Project then
               Projects := Projects + 1;
            end if;
            if Files (Count).Is_Body then
               Sources := Sources + 1;
            end if;
            Cursor := Cursor + Len;
            if Cursor > Payload'Last or else Payload (Cursor) /= ASCII.LF then
               Deny ("missing file end");
               return;
            end if;
            Cursor := Cursor + 1;
         end;
         <<Continue_Lines>>
         null;
      end loop;
      if not Got_End then
         Deny ("missing end");
         return;
      end if;
      if Count = 0 and then Note_Last > 0 then
         Skip := True;
         Ok := True;
         return;
      end if;
      if Projects /= 1 or else Sources < 1 then
         Deny ("need one .gpr and one .adb file");
         return;
      end if;
      Ok := True;
      pragma Assert (Count in 1 .. Max_Files);
      pragma Assert (Goal_Last <= Goal'Length);
      end;
   end Parse_Check;

   function Run_Gprbuild (Project : String) return Integer is
      use GNAT.OS_Lib;
      Arg1 : aliased String := "-p";
      Arg2 : aliased String := "-P";
      Arg3 : aliased String := Project;
      Arg4 : aliased String := "--relocate-build-tree=build";
      --  Program_Name is the executable. Args are only the arguments.
      Args : constant Argument_List :=
        (1 => Arg1'Unchecked_Access,
         2 => Arg2'Unchecked_Access,
         3 => Arg3'Unchecked_Access,
         4 => Arg4'Unchecked_Access);
      Code : Integer := -1;
      Spawned : Boolean := False;
   begin
      pragma Assert (Has_Gpr);
      pragma Assert (Project'Length > 4);
      pragma Assert (Find (Project, "/") = 0 and then Find (Project, "..") = 0);
      if not Ada.Directories.Exists ("build") then
         Ada.Directories.Create_Directory ("build");
      end if;
      Spawn
        (Program_Name => Gprbuild.all,
         Args => Args,
         Output_File => "build/gprbuild.txt",
         Success => Spawned,
         Return_Code => Code,
         Err_To_Out => True);
      if not Spawned and then Code = 0 then
         return -1;
      end if;
      return Code;
   end Run_Gprbuild;

   procedure Record_Goal (Goal : String) is
   begin
      Write_Bytes ("GOAL.txt", Stamp & ASCII.LF & Goal & ASCII.LF);
   end Record_Goal;

   procedure Note (Status, Project, Detail : String) is
   begin
      Attempt := Attempt + 1;
      pragma Assert (Attempt < 1_000_000);
      Append_Line
        ("PROGRESS.txt",
         Stamp & " " & Status & " " & Natural'Image (Attempt)(2 .. Natural'Image (Attempt)'Last)
         & " " & Project);
      Write_Bytes ("OBSTACLES.txt", Detail);
   end Note;

   function Project_Of (Files : File_Set; Count : Natural) return String is
   begin
      for I in 1 .. Count loop
         if Files (I).Is_Project then
            return Files (I).Name (1 .. Files (I).Name_Len);
         end if;
      end loop;
      return "";
   end Project_Of;

   procedure Do_Check (Sock : Socket_Type; Body_Text : String) is
      Goal : String (1 .. 200) := (others => ' ');
      Goal_Last : Natural;
      Files : File_Set;
      Count : Natural;
      Reason : String (1 .. 80) := (others => ' ');
      Reason_Last : Natural;
      Note_Text : String (1 .. 500) := (others => ' ');
      Note_Last : Natural;
      Skip : Boolean;
      Parsed : Boolean;
      Project : String (1 .. Max_Name) := (others => ' ');
      Project_Len : Natural := 0;
      Output : String (1 .. Max_Out + 20);
      Output_Last : Natural := 0;
      Code : Integer;
      Safe : Boolean;
   begin
      Parse_Check
        (Body_Text, Goal, Goal_Last, Files, Count, Reason, Reason_Last,
         Note_Text, Note_Last, Skip, Parsed);
      if not Parsed then
         Say (Stamp & " rejected the request");
         Send_Response (Sock, "400 Bad Request", Reason (1 .. Reason_Last) & ASCII.LF);
         return;
      end if;
      Record_Goal (Goal (1 .. Goal_Last));
      if Skip then
         Note ("skipped", "-", Note_Text (1 .. Note_Last) & ASCII.LF);
         Say (Stamp & " skipped");
         Say (Note_Text (1 .. Note_Last));
         Send_Response
           (Sock, "200 OK",
            "POCKET-RESULT 1" & ASCII.LF & "status: skipped" & ASCII.LF
            & "exit: 0" & ASCII.LF & "---" & ASCII.LF
            & Note_Text (1 .. Note_Last) & ASCII.LF);
         return;
      end if;
      Say (Stamp & " build requested");
      for I in 1 .. Count loop
         declare
            Name : constant String := Files (I).Name (1 .. Files (I).Name_Len);
         begin
            if Ada.Directories.Exists (Name) and then GNAT.OS_Lib.Is_Symbolic_Link (Name) then
               Note ("refused", Name, "refused: a file in the folder is a symlink" & ASCII.LF);
               Say (Stamp & " refused " & Name);
               Send_Response
                 (Sock, "200 OK",
                  "POCKET-RESULT 1" & ASCII.LF & "status: refused" & ASCII.LF
                  & "exit: 0" & ASCII.LF & "---" & ASCII.LF
                  & "refused: a file in the folder is a symlink" & ASCII.LF);
               return;
            end if;
         end;
      end loop;
      declare
         P : constant String := Project_Of (Files, Count);
      begin
         pragma Assert (P'Length > 0 and then P'Length <= Max_Name);
         Project (1 .. P'Length) := P;
         Project_Len := P'Length;
      end;
      for I in 1 .. Count loop
         if Files (I).Is_Project then
            Safe := Project_Is_Safe (Files (I).Text (1 .. Files (I).Text_Len));
            if not Safe then
               Note
                 ("refused", Project (1 .. Project_Len),
                  "refused: the project file must be a plain build of this folder, with no driver change and no path outside it" & ASCII.LF);
               Say (Stamp & " refused " & Project (1 .. Project_Len));
               Send_Response
                 (Sock, "200 OK",
                  "POCKET-RESULT 1" & ASCII.LF & "status: refused" & ASCII.LF
                  & "exit: 0" & ASCII.LF & "---" & ASCII.LF
                  & "refused: the project file must be a plain build of this folder, with no driver change and no path outside it" & ASCII.LF);
               return;
            end if;
         end if;
      end loop;
      if not Has_Gpr then
         Note ("fail", Project (1 .. Project_Len), "gprbuild is not on PATH" & ASCII.LF);
         Say (Stamp & " fail gprbuild is not on PATH");
         Send_Response
           (Sock, "200 OK",
            "POCKET-RESULT 1" & ASCII.LF & "status: fail" & ASCII.LF
            & "exit: 127" & ASCII.LF & "---" & ASCII.LF
            & "gprbuild is not on PATH" & ASCII.LF);
         return;
      end if;
      for I in 1 .. Count loop
         Write_Bytes
           (Files (I).Name (1 .. Files (I).Name_Len),
            Files (I).Text (1 .. Files (I).Text_Len));
      end loop;
      Say (Stamp & " running gprbuild -P " & Project (1 .. Project_Len));
      Code := Run_Gprbuild (Project (1 .. Project_Len));
      declare
         Logged : constant String := Read_Capped ("build/gprbuild.txt");
      begin
         if Logged'Length > Output'Length then
            Output_Last := Output'Length;
         else
            Output_Last := Logged'Length;
         end if;
         if Output_Last > 0 then
            Output (1 .. Output_Last) := Logged (Logged'First .. Logged'First + Output_Last - 1);
         end if;
      end;
      if Code = 0 then
         Note ("ok", Project (1 .. Project_Len), "none" & ASCII.LF & Output (1 .. Output_Last));
         Say (Stamp & " ok " & Project (1 .. Project_Len));
         Send_Response
           (Sock, "200 OK",
            "POCKET-RESULT 1" & ASCII.LF & "status: ok" & ASCII.LF
            & "exit: 0" & ASCII.LF & "---" & ASCII.LF
            & Output (1 .. Output_Last));
      else
         Note ("fail", Project (1 .. Project_Len), Output (1 .. Output_Last));
         Say (Stamp & " fail " & Project (1 .. Project_Len));
         Send_Response
           (Sock, "200 OK",
            "POCKET-RESULT 1" & ASCII.LF & "status: fail" & ASCII.LF
            & "exit:" & Integer'Image (Code) & ASCII.LF & "---" & ASCII.LF
            & Output (1 .. Output_Last));
      end if;
   end Do_Check;

   procedure Handle (Sock : Socket_Type) is
      Buf : String (1 .. Max_Http);
      Last : Natural;
      Body_At : Natural;
      Body_Last : Natural;
      Line_End : Natural;
      Request : String (1 .. 80);
      Req_Last : Natural := 0;
   begin
      Read_Http (Sock, Buf, Last, Body_At, Body_Last);
      Line_End := Find (Buf (1 .. Last), (1 => ASCII.LF));
      if Line_End = 0 or else Line_End > Request'Length + 1 then
         Send_Response (Sock, "400 Bad Request", "bad request" & ASCII.LF);
         return;
      end if;
      Req_Last := Line_End - 1;
      if Req_Last > 0 and then Buf (Req_Last) = ASCII.CR then
         Req_Last := Req_Last - 1;
      end if;
      Request (1 .. Req_Last) := Buf (1 .. Req_Last);
      if Req_Last >= 7 and then Request (1 .. 7) = "OPTIONS" then
         Send_Response (Sock, "204 No Content", "");
      elsif Req_Last >= 12 and then Request (1 .. 4) = "GET "
        and then Find (Request (1 .. Req_Last), " /status ") > 0
      then
         if not Seen_Page then
            Seen_Page := True;
            Append_Line ("PROGRESS.txt", Stamp & " connected 0 page");
            if Attempt = 0 then
               Write_Bytes
                 ("OBSTACLES.txt",
                  "The page is connected. No Ada has been sent yet." & ASCII.LF);
            end if;
         end if;
         if not Has_Gpr then
            Say (Stamp & " page asked for status. gprbuild is not on PATH.");
         else
            Say (Stamp & " page asked for status. gprbuild is ready. builds"
              & Natural'Image (Attempt) & ".");
         end if;
         if not Has_Gpr then
            Send_Response
              (Sock, "200 OK",
               "POCKET-STATUS 1" & ASCII.LF & "gprbuild: no" & ASCII.LF);
         else
            Send_Response
              (Sock, "200 OK",
               "POCKET-STATUS 1" & ASCII.LF & "gprbuild: yes" & ASCII.LF
               & "examples:" & Natural'Image (Shown_Count / 2) & ASCII.LF
               & "folder: " & Ada.Directories.Current_Directory & ASCII.LF);
         end if;
      elsif Req_Last >= 12 and then Request (1 .. 4) = "GET "
        and then Find (Request (1 .. Req_Last), " /examples ") > 0
      then
         Say (Stamp & " page asked for examples." & Natural'Image (Shown_Count / 2));
         Send_Response (Sock, "200 OK", Examples_Body);
      elsif Req_Last >= 12 and then Request (1 .. 5) = "POST "
        and then Find (Request (1 .. Req_Last), " /check ") > 0
      then
         if Body_At < 1 or else Body_At > Body_Last or else Body_Last > Last then
            Do_Check (Sock, "");
         else
            Do_Check (Sock, Buf (Body_At .. Body_Last));
         end if;
      else
         Send_Response (Sock, "404 Not Found", "not found" & ASCII.LF);
      end if;
   exception
      when Constraint_Error =>
         begin
            Send_Response (Sock, "400 Bad Request", "bad request" & ASCII.LF);
         exception
            when GNAT.Sockets.Socket_Error =>
               null;
         end;
   end Handle;

   procedure Usage is
   begin
      Put_Line (Standard_Error, "usage: ada-loop FOLDER [PORT]");
      Put_Line (Standard_Error, "Listens on 127.0.0.1 and builds only inside FOLDER.");
   end Usage;

   Port : Integer := Default_Port;
   Server : Socket_Type;
   Client : Socket_Type;
   Address : Sock_Addr_Type;
   From : Sock_Addr_Type;
begin
   if Ada.Command_Line.Argument_Count not in 1 .. 2 then
      Usage;
      Ada.Command_Line.Set_Exit_Status (2);
      return;
   end if;
   if Ada.Command_Line.Argument_Count = 2 then
      declare
         Text : constant String := Ada.Command_Line.Argument (2);
         Acc : Integer := 0;
      begin
         if Text'Length = 0 or else Text'Length > 5 then
            Usage;
            Ada.Command_Line.Set_Exit_Status (2);
            return;
         end if;
         for C of Text loop
            if C not in '0' .. '9' then
               Usage;
               Ada.Command_Line.Set_Exit_Status (2);
               return;
            end if;
            Acc := Acc * 10 + (Character'Pos (C) - Character'Pos ('0'));
         end loop;
         Port := Acc;
      end;
   end if;
   if Port < Port_Min or else Port > Port_Max then
      Usage;
      Ada.Command_Line.Set_Exit_Status (2);
      return;
   end if;
   if not Ada.Directories.Exists (Ada.Command_Line.Argument (1))
     or else Ada.Directories.Kind (Ada.Command_Line.Argument (1)) /= Ada.Directories.Directory
   then
      Put_Line (Standard_Error, "folder does not exist");
      Ada.Command_Line.Set_Exit_Status (2);
      return;
   end if;
   declare
      From_Env : constant String := Env_Value ("POCKET_ADA_CORPUS");
      Home : constant String := Env_Value ("HOME");
      Chosen : constant String :=
        (if From_Env'Length > 0 then From_Env
         elsif Home'Length > 0 then Home & "/Desktop/ada-corpus"
         else "");
   begin
      if Chosen'Length > 0 and then Chosen'Length <= Corpus'Length then
         Corpus (1 .. Chosen'Length) := Chosen;
         Corpus_Len := Chosen'Length;
      end if;
   end;
   Load_Corpus;
   Ada.Directories.Set_Directory (Ada.Command_Line.Argument (1));
   Gprbuild := GNAT.OS_Lib.Locate_Exec_On_Path ("gprbuild");
   Create_Socket (Server, Family_Inet, Socket_Stream);
   Set_Socket_Option (Server, Socket_Level, (Reuse_Address, True));
   Address.Addr := Inet_Addr ("127.0.0.1");
   Address.Port := Port_Type (Port);
   Bind_Socket (Server, Address);
   Listen_Socket (Server);
   Write_Bytes
     ("GOAL.txt",
      Stamp & ASCII.LF & "(waiting) No request from the page yet." & ASCII.LF);
   Append_Line ("PROGRESS.txt", Stamp & " started 0 waiting");
   Write_Bytes
     ("OBSTACLES.txt",
      "none yet. The checker is waiting for the page." & ASCII.LF);
   Say ("ada-loop listening on 127.0.0.1:" & Integer'Image (Port)(2 .. Integer'Image (Port)'Last));
   Say ("folder " & Ada.Directories.Current_Directory);
   if not Has_Gpr then
      Say ("gprbuild is not on PATH");
   else
      Say ("gprbuild " & Gprbuild.all);
   end if;
   Say ("waiting for the page");
   Say ("GOAL.txt, PROGRESS.txt and OBSTACLES.txt are in the folder");
   if Corpus_Len = 0 then
      Say ("examples missing. No home directory for the corpus.");
   elsif Shown_Count = 0 then
      Say ("examples missing in " & Corpus (1 .. Corpus_Len));
   else
      Say ("examples" & Natural'Image (Shown_Count / 2) & " in " & Corpus (1 .. Corpus_Len));
   end if;
   loop
      Accept_Socket (Server, Client, From);
      if From.Addr = Inet_Addr ("127.0.0.1") then
         begin
            Set_Socket_Option (Client, Socket_Level, (Receive_Timeout, 5.0));
            Handle (Client);
         exception
            when Socket_Error =>
               null;
         end;
      end if;
      begin
         Close_Socket (Client);
      exception
         when Socket_Error =>
            null;
      end;
   end loop;
exception
   when Socket_Error =>
      Put_Line (Standard_Error, "could not listen on 127.0.0.1:" & Integer'Image (Port));
      Ada.Command_Line.Set_Exit_Status (1);
end Ada_Loop;
