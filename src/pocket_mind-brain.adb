with Pocket_Mind.Nlse;
with Pocket_Mind.Bytes;
with Pocket_Mind.Crc;
use type Pocket_Mind.U32;
use type Pocket_Mind.U64;

package body Pocket_Mind.Brain is

   procedure Bump (C : in out Counter) is
   begin
      if C < Counter'Last then
         C := C + 1;
      end if;
   end Bump;

   procedure Init (W : out World; Seed : U64) is
      S : U64 := Seed;
   begin
      if S = 0 then
         S := 1;
      end if;
      W.Seed := S;
      Net.Init (W.Model, S);
      Memory.Clear (W.Mem);
      W.Steps := 0;
      W.Loss := 5_000;
      W.Sat := 0;
      W.Chars := 0;
      W.Best := 5_000;
      W.Since := 0;
      W.Ring := [others => 0];
      W.Ring_Len := 0;
      W.Ring_At := 0;
      W.Last := 0;
      W.P_Mem := 40;
      W.P_Rec := 60;
      W.P_Tiny := 30;
      W.P_Brief := 50;
      W.Note := [others => 0];
      W.Note_Len := 0;
   end Init;

   procedure Observe (W : in out World; Data : Byte_Buf) is
      Pos : Natural;
      Sym : Symbol;
   begin
      for I in Data'Range loop
         if W.Ring_Len = Ring_Cap then
            W.Ring_At := (W.Ring_At + 1) mod Ring_Cap;
            W.Ring_Len := W.Ring_Len - 1;
         end if;
         Pos := (W.Ring_At + W.Ring_Len) mod Ring_Cap;
         Sym := To_Symbol (Natural (Data (I)));
         W.Ring (Pos) := Sym;
         W.Ring_Len := W.Ring_Len + 1;
         Bump (W.Chars);
      end loop;
   end Observe;

   procedure Note (W : in out World; Role : Natural; Data : Byte_Buf) is
      Lat : Memory.Latent := [others => 0];
      N   : Natural;
   begin
      if Data'Length = 0 then
         return;
      end if;
      for I in 1 .. Latent_Dim loop
         Lat (I) := Integer (Net.Hidden (W.Model, I));
      end loop;
      Memory.Note (W.Mem, Role, Data, Lat);
      N := Data'Length;
      if N > Text_Cap then
         N := Text_Cap;
      end if;
      W.Note := [others => 0];
      W.Note_Len := N;
      for I in 0 .. N - 1 loop
         W.Note (I) := Data (Data'First + I);
      end loop;
   end Note;

   procedure Set_Mark
     (W : in out World; Data : Byte_Buf; Mark : Natural; Updated : out Boolean)
   is
   begin
      Memory.Set_Mark (W.Mem, Data, Mark, Updated);
   end Set_Mark;

   function Train (W : in out World; Steps : Natural) return Integer is
      Ran  : Natural := 0;
      Sum  : Long_Long_Integer := 0;
      One  : Loss_Milli;
      Mean : Natural;
      Target : Symbol;
   begin
      if Steps = 0 or else W.Ring_Len = 0 then
         return -1;
      end if;
      while Ran < Steps and then W.Ring_Len > 0 and then W.Steps < Counter'Last
      loop
         Target := W.Ring (W.Ring_At);
         W.Ring_At := (W.Ring_At + 1) mod Ring_Cap;
         W.Ring_Len := W.Ring_Len - 1;
         Net.Set_Live (W.Model, W.Steps);
         Net.Step (W.Model, W.Last, Target, One, W.Sat);
         W.Last := Target;
         Sum := Sum + Long_Long_Integer (One);
         Ran := Ran + 1;
         Bump (W.Steps);
      end loop;
      if Ran = 0 then
         return -1;
      end if;
      Net.Set_Live (W.Model, W.Steps);
      Mean := Natural (Sum / Long_Long_Integer (Ran));
      W.Loss := (W.Loss * 3 + Mean) / 4;
      if Mean < W.Best then
         W.Best := Mean;
         W.Since := 0;
         if W.P_Mem < 100 then
            W.P_Mem := W.P_Mem + 1;
         end if;
      else
         if W.Since <= Counter'Last - Ran then
            W.Since := W.Since + Ran;
         end if;
         if W.Since > 80 and then W.P_Mem > 0 then
            W.P_Mem := W.P_Mem - 1;
            W.Since := 0;
         end if;
      end if;
      return Integer (Mean);
   end Train;

   procedure Consolidate (W : in out World) is
   begin
      Memory.Consolidate (W.Mem);
   end Consolidate;

   procedure Generate
     (W : in out World; Max_Len : Natural; Buf : out Byte_Buf; Len : out Natural)
   is
      N   : Natural := Max_Len;
      S   : Symbol;
      Run : Natural := 0;
      Prev : Symbol := 0;
   begin
      if N > 180 then
         N := 180;
      end if;
      if N > Buf'Length then
         N := Buf'Length;
      end if;
      Buf := [others => 0];
      if N = 0 then
         Len := 0;
         return;
      end if;
      for I in 0 .. N - 1 loop
         S := Net.Choose (W.Model, Prev, Run);
         if I > 0 and then S = Prev then
            Run := Run + 1;
         else
            Run := 1;
         end if;
         Prev := S;
         Buf (Buf'First + I) := From_Symbol (S);
         Net.Forward (W.Model, S);
      end loop;
      Len := N;
   end Generate;

   function Query (W : World; Which : Integer) return Integer is
   begin
      case Which is
         when 0 => return Integer (W.Steps);
         when 1 => return Integer (W.Loss);
         when 2 => return Net.Live_Now (W.Model);
         when 3 => return Memory.Used_Count (W.Mem);
         when 4 => return Integer (W.Sat);
         when 6 => return W.P_Mem;
         when 7 => return W.P_Rec;
         when 8 => return W.P_Tiny;
         when 9 => return W.P_Brief;
         when 10 => return Integer (Judge (W));
         when 11 => return Integer (W.Chars);
         when 12 => return Integer (W.Best);
         when 13 => return Integer (W.Since);
         when 14 => return State_Size;
         when 15 => return W.Note_Len;
         when others => return -1;
      end case;
   end Query;

   function Has_Phrase (W : World; Needle : String) return Boolean is
      N : constant Natural := Needle'Length;
      B : Natural;
   begin
      if N = 0 or else W.Note_Len < N then
         return False;
      end if;
      for I in 0 .. W.Note_Len - N loop
         for J in 0 .. N - 1 loop
            B := Natural (W.Note (I + J));
            if B in 65 .. 90 then
               B := B + 32;
            end if;
            if B /= Character'Pos (Needle (Needle'First + J)) then
               goto Next_Start;
            end if;
         end loop;
         return True;
         <<Next_Start>>
      end loop;
      return False;
   end Has_Phrase;

   function Judge (W : World) return Natural is
   begin
      if Has_Phrase (W, "stuck") or else Has_Phrase (W, "nowhere")
        or else Has_Phrase (W, "confused") or else Has_Phrase (W, "huh")
      then
         return 4;
      end if;
      if W.Steps > 150 and then W.Since > 150 then
         return 3;
      end if;
      return 0;
   end Judge;

   procedure Write_Nlse
     (W : World; Buf : out Byte_Buf; Len : out Natural; Code : out Status_Code)
   is
      Count : Natural := 0;
      Mant  : Byte_Buf (0 .. Mem_Cap * Latent_Dim * 4 - 1) := [others => 0];
      Cursor    : Natural := 0;
      Value : Integer;
   begin
      Buf := [others => 0];
      for I in Mem_Index loop
         if Memory.Slot_Used (W.Mem, I) then
            Count := Count + 1;
            for D in 1 .. Latent_Dim loop
               Value := Memory.Slot_Lat (W.Mem, I, D);
               if Value not in -2 ** 30 .. 2 ** 30 then
                  Len := 0;
                  Code := Bad_Range;
                  return;
               end if;
               Bytes.Put_I32 (Mant, Cursor, Value);
            end loop;
         end if;
      end loop;
      if Count = 0 then
         Count := 1;
         for D in 1 .. Latent_Dim loop
            Bytes.Put_I32 (Mant, Cursor, Integer (Net.Hidden (W.Model, D)));
         end loop;
      end if;
      pragma Assert (Count >= 1 and then Count <= Mem_Cap);
      Nlse.Encode
        (Steps => Count,
         Layer => W.Steps,
         Mant  => Mant (0 .. Count * Latent_Dim * 4 - 1),
         Buf   => Buf,
         Len   => Len,
         Code  => Code);
   end Write_Nlse;

   procedure Add_Char (Buf : in out Byte_Buf; Cursor : in out Natural; C : Character) is
   begin
      pragma Assert (Cursor in Buf'Range);
      Buf (Cursor) := U8 (Character'Pos (C));
      Cursor := Cursor + 1;
   end Add_Char;

   procedure Add_Str (Buf : in out Byte_Buf; Cursor : in out Natural; S : String) is
   begin
      for I in S'Range loop
         Add_Char (Buf, Cursor, S (I));
      end loop;
   end Add_Str;

   procedure Add_Nat (Buf : in out Byte_Buf; Cursor : in out Natural; V : Natural) is
      Digs : String (1 .. 10) := [others => '0'];
      N    : Natural := V;
      L    : Natural := 0;
   begin
      if N = 0 then
         Add_Char (Buf, Cursor, '0');
         return;
      end if;
      while N > 0 loop
         L := L + 1;
         Digs (L) := Character'Val (48 + (N mod 10));
         N := N / 10;
      end loop;
      for I in reverse 1 .. L loop
         Add_Char (Buf, Cursor, Digs (I));
      end loop;
   end Add_Nat;

   procedure Write_Gloss (W : World; Buf : out Byte_Buf; Len : out Natural) is
      Cursor : Natural := 0;
      B  : Natural;
   begin
      Buf := [others => 0];
      Add_Str (Buf, Cursor, "steps=");
      Add_Nat (Buf, Cursor, W.Steps);
      Add_Str (Buf, Cursor, Character'Val (10) & "loss_milli=");
      Add_Nat (Buf, Cursor, W.Loss);
      Add_Str (Buf, Cursor, Character'Val (10) & "live_hidden=");
      Add_Nat (Buf, Cursor, Net.Live_Now (W.Model));
      Add_Str (Buf, Cursor, Character'Val (10) & "memories=");
      Add_Nat (Buf, Cursor, Memory.Used_Count (W.Mem));
      Add_Str (Buf, Cursor, Character'Val (10) & "prompt=");
      Add_Nat (Buf, Cursor, W.P_Mem);
      Add_Char (Buf, Cursor, ',');
      Add_Nat (Buf, Cursor, W.P_Rec);
      Add_Char (Buf, Cursor, ',');
      Add_Nat (Buf, Cursor, W.P_Tiny);
      Add_Char (Buf, Cursor, ',');
      Add_Nat (Buf, Cursor, W.P_Brief);
      Add_Char (Buf, Cursor, Character'Val (10));
      for I in Mem_Index loop
         if Memory.Slot_Used (W.Mem, I) then
            Add_Str (Buf, Cursor, "- ");
            Add_Nat (Buf, Cursor, Memory.Slot_Score (W.Mem, I));
            Add_Char (Buf, Cursor, ' ');
            if Memory.Slot_Mark (W.Mem, I) = 1 then
               Add_Char (Buf, Cursor, '+');
               Add_Char (Buf, Cursor, ' ');
            elsif Memory.Slot_Mark (W.Mem, I) = 2 then
               Add_Char (Buf, Cursor, '-');
               Add_Char (Buf, Cursor, ' ');
            elsif Memory.Slot_Mark (W.Mem, I) = 3 then
               Add_Char (Buf, Cursor, '!');
               Add_Char (Buf, Cursor, ' ');
            end if;
            if Memory.Slot_Role (W.Mem, I) = 1 then
               Add_Str (Buf, Cursor, "a: ");
            else
               Add_Str (Buf, Cursor, "u: ");
            end if;
            for J in 1 .. Memory.Slot_Len (W.Mem, I) loop
               B := Natural (Memory.Slot_Byte (W.Mem, I, J));
               if B in 32 .. 126 then
                  Add_Char (Buf, Cursor, Character'Val (B));
               else
                  Add_Char (Buf, Cursor, '.');
               end if;
            end loop;
            Add_Char (Buf, Cursor, Character'Val (10));
         end if;
      end loop;
      pragma Assert (Cursor < Buf'Length);
      Len := Cursor;
   end Write_Gloss;

   procedure Export_State (W : World; Buf : out Byte_Buf) is
      Cursor : Natural := 0;
   begin
      Buf := [others => 0];
      Bytes.Put_U32 (Buf, Cursor, 16#5453_4D50#);  --  'PMST' little-endian
      Bytes.Put_U32 (Buf, Cursor, U32 (Core_Version));
      Bytes.Put_U64 (Buf, Cursor, W.Seed);
      Bytes.Put_U32 (Buf, Cursor, U32 (W.Steps));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.Loss));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.Sat));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.Chars));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.Best));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.Since));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.Ring_Len));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.Ring_At));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.Last));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.P_Mem));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.P_Rec));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.P_Tiny));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.P_Brief));
      Bytes.Put_U32 (Buf, Cursor, U32 (Net.Live_Now (W.Model)));
      Bytes.Put_U32 (Buf, Cursor, U32 (W.Note_Len));
      Bytes.Put_U32 (Buf, Cursor, 0);
      pragma Assert (Cursor = Header_Bytes);
      for I in 0 .. Ring_Cap - 1 loop
         Bytes.Put_U8 (Buf, Cursor, U8 (W.Ring (I)));
      end loop;
      for I in 0 .. Text_Cap - 1 loop
         Bytes.Put_U8 (Buf, Cursor, W.Note (I));
      end loop;
      Net.Save_Weights (W.Model, Buf, Cursor);
      Memory.Save (W.Mem, Buf, Cursor);
      pragma Assert (Cursor = State_Size - 4);
      Bytes.Put_U32 (Buf, Cursor, Crc.CRC32 (Buf (0 .. Cursor - 1)));
      pragma Assert (Cursor = State_Size);
   end Export_State;

   procedure Import_State
     (W : in out World; Buf : Byte_Buf; Code : out Status_Code)
   is
      Cursor    : Natural := 0;
      Magic : U32;
      Ver   : U32;
      Live  : U32;
      Pad   : U32;
      Sum   : U32;
      Fits  : Boolean;
      Fresh : World;
   begin
      if Buf'Length < State_Size then
         Code := Bad_Length;
         return;
      end if;
      Sum := Crc.CRC32 (Buf (0 .. State_Size - 5));
      Magic := Bytes.Get_U32 (Buf, Cursor);
      if Magic /= 16#5453_4D50# then
         Code := Bad_Magic;
         return;
      end if;
      Ver := Bytes.Get_U32 (Buf, Cursor);
      if Ver /= U32 (Core_Version) then
         Code := Bad_Version;
         return;
      end if;
      Fresh.Seed := Bytes.Get_U64 (Buf, Cursor);
      declare
         function Take (Limit : Natural) return Natural is
            V : constant U32 := Bytes.Get_U32 (Buf, Cursor);
         begin
            if V > U32 (Limit) then
               Fits := False;
               return 0;
            end if;
            return Natural (V);
         end Take;
      begin
         Fits := True;
         Fresh.Steps := Counter (Take (Counter'Last));
         Fresh.Loss := Take (Loss_Max);
         Fresh.Sat := Counter (Take (Counter'Last));
         Fresh.Chars := Counter (Take (Counter'Last));
         Fresh.Best := Take (Loss_Max);
         Fresh.Since := Counter (Take (Counter'Last));
         Fresh.Ring_Len := Take (Ring_Cap);
         Fresh.Ring_At := Take (Ring_Cap - 1);
         Fresh.Last := Symbol (Take (Symbol'Last));
         Fresh.P_Mem := Take (100);
         Fresh.P_Rec := Take (100);
         Fresh.P_Tiny := Take (100);
         Fresh.P_Brief := Take (100);
         Live := U32 (Take (Hidden_Max));
         Fresh.Note_Len := Take (Text_Cap);
         Pad := Bytes.Get_U32 (Buf, Cursor);
      end;
      if not Fits then
         Code := Bad_Range;
         return;
      end if;
      if Pad /= 0 or else Fresh.Ring_Len > Ring_Cap
        or else Fresh.Ring_At >= Ring_Cap
        or else Fresh.Note_Len > Text_Cap
        or else Fresh.P_Mem > 100 or else Fresh.P_Rec > 100
        or else Fresh.P_Tiny > 100 or else Fresh.P_Brief > 100
        or else Live < U32 (Live_Min) or else Live > U32 (Hidden_Max)
        or else Fresh.Loss > Loss_Max
      then
         Code := Bad_Range;
         return;
      end if;
      for I in 0 .. Ring_Cap - 1 loop
         declare
            B : constant U8 := Bytes.Get_U8 (Buf, Cursor);
         begin
            if Natural (B) > Symbol'Last then
               Code := Bad_Range;
               return;
            end if;
            Fresh.Ring (I) := Symbol (B);
         end;
      end loop;
      for I in 0 .. Text_Cap - 1 loop
         Fresh.Note (I) := Bytes.Get_U8 (Buf, Cursor);
      end loop;
      Net.Load_Weights (Fresh.Model, Buf, Cursor, Fits);
      if not Fits then
         Code := Bad_Range;
         return;
      end if;
      Net.Set_Live (Fresh.Model, Fresh.Steps);
      if Net.Live_Now (Fresh.Model) /= Positive (Live) then
         --  Live is a function of the step count. A mismatch means a bad file.
         Code := Bad_Range;
         return;
      end if;
      Memory.Load (Fresh.Mem, Buf, Cursor, Fits);
      if not Fits then
         Code := Bad_Range;
         return;
      end if;
      if Cursor /= State_Size - 4 then
         Code := Bad_Length;
         return;
      end if;
      if Bytes.Get_U32 (Buf, Cursor) /= Sum then
         Code := Bad_Checksum;
         return;
      end if;
      W := Fresh;
      Code := Ok;
   end Import_State;

   function Hash (W : World) return U32 is
      Buf : Byte_Buf (0 .. State_Size - 1);
   begin
      Export_State (W, Buf);
      return Crc.CRC32 (Buf);
   end Hash;

   function Memory_Score (W : World; Index : Natural) return Integer is
     (if Memory.Slot_Used (W.Mem, Index)
      then Integer (Memory.Slot_Score (W.Mem, Index)) else -1);

   function Memory_Role (W : World; Index : Natural) return Integer is
     (if Memory.Slot_Used (W.Mem, Index)
      then Memory.Slot_Role (W.Mem, Index) else -1);

   function Memory_Len (W : World; Index : Natural) return Integer is
     (if Memory.Slot_Used (W.Mem, Index)
      then Memory.Slot_Len (W.Mem, Index) else -1);

   function Memory_Byte (W : World; Index : Natural; Pos : Positive) return Integer is
     (if Memory.Slot_Used (W.Mem, Index) and then Pos <= Memory.Slot_Len (W.Mem, Index)
      then Integer (Memory.Slot_Byte (W.Mem, Index, Pos)) else -1);

end Pocket_Mind.Brain;
