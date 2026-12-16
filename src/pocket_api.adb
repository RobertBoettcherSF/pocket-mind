with Pocket_Mind.Brain;
with Pocket_Mind.Nlse;
use type Pocket_Mind.Status_Code;

package body Pocket_API is

   W : Pocket_Mind.Brain.World;
   Is_Ready : Boolean := False;

   Text : Pocket_Mind.Byte_Buf (0 .. Pocket_Mind.Text_Cap - 1) := [others => 0];
   Gloss : Pocket_Mind.Byte_Buf (0 .. Pocket_Mind.Gloss_Cap - 1) := [others => 0];
   Nlse : Pocket_Mind.Byte_Buf (0 .. Pocket_Mind.Nlse_Cap - 1) := [others => 0];
   State : Pocket_Mind.Byte_Buf (0 .. Pocket_Mind.State_Size - 1) := [others => 0];

   Nlse_Length : Natural := 0;
   Gloss_Length : Natural := 0;

   procedure Put_Exception
     (Msg  : System.Address;
      Size : Interfaces.Unsigned_32;
      Line : Interfaces.Unsigned_32)
   with Export, Convention => C, External_Name => "__gnat_put_exception";

   procedure Put_Exception
     (Msg  : System.Address;
      Size : Interfaces.Unsigned_32;
      Line : Interfaces.Unsigned_32)
   is
      pragma Unreferenced (Msg, Size, Line);
   begin
      null;
   end Put_Exception;

   procedure Init (Seed : Integer) is
      S : Pocket_Mind.U64;
   begin
      if Seed <= 0 then
         S := 1;
      else
         S := Pocket_Mind.U64 (Seed);
      end if;
      Pocket_Mind.Brain.Init (W, S);
      Is_Ready := True;
      Nlse_Length := 0;
      Gloss_Length := 0;
   end Init;

   function Ready return Integer is
     (if Is_Ready then 1 else 0);

   function Text_Ptr return System.Address is
     (Text (Text'First)'Address);

   function Text_Cap return Integer is (Pocket_Mind.Text_Cap);

   function Observe (Len : Integer) return Integer is
   begin
      if not Is_Ready or else Len < 0 or else Len > Pocket_Mind.Text_Cap then
         return -1;
      end if;
      if Len = 0 then
         return 0;
      end if;
      Pocket_Mind.Brain.Observe (W, Text (0 .. Len - 1));
      return 0;
   end Observe;

   function Note (Len : Integer; Role : Integer) return Integer is
   begin
      if not Is_Ready or else Len < 0 or else Len > Pocket_Mind.Text_Cap then
         return -1;
      end if;
      if Len = 0 then
         return 0;
      end if;
      Pocket_Mind.Brain.Note (W, Role, Text (0 .. Len - 1));
      return 0;
   end Note;

   function Mark (Len : Integer; Code : Integer) return Integer is
      Updated : Boolean;
   begin
      if not Is_Ready or else Len <= 0 or else Len > Pocket_Mind.Text_Cap
        or else Code not in 0 .. 3
      then
         return -1;
      end if;
      Pocket_Mind.Brain.Set_Mark (W, Text (0 .. Len - 1), Code, Updated);
      if Updated then
         return 0;
      end if;
      return -1;
   end Mark;

   function Train (Steps : Integer) return Integer is
   begin
      if not Is_Ready or else Steps < 0 then
         return -1;
      end if;
      return Pocket_Mind.Brain.Train (W, Steps);
   end Train;

   function Do_Consolidate return Integer is
   begin
      if not Is_Ready then
         return -1;
      end if;
      Pocket_Mind.Brain.Consolidate (W);
      return 0;
   end Do_Consolidate;

   function Generate (Max_Len : Integer) return Integer is
      Len : Natural;
   begin
      if not Is_Ready or else Max_Len <= 0 then
         return -1;
      end if;
      Pocket_Mind.Brain.Generate (W, Natural (Max_Len), Text, Len);
      return Integer (Len);
   end Generate;

   function Query (Which : Integer) return Integer is
   begin
      if not Is_Ready then
         return -1;
      end if;
      return Pocket_Mind.Brain.Query (W, Which);
   end Query;

   function Judge return Integer is
   begin
      if not Is_Ready then
         return -1;
      end if;
      return Pocket_Mind.Brain.Judge (W);
   end Judge;

   function Write_Nlse return Integer is
      Code : Pocket_Mind.Status_Code;
      Len  : Natural;
   begin
      if not Is_Ready then
         return -1;
      end if;
      Pocket_Mind.Brain.Write_Nlse (W, Nlse, Len, Code);
      if Code /= Pocket_Mind.Ok then
         Nlse_Length := 0;
         return -Pocket_Mind.Status_Value (Code);
      end if;
      Nlse_Length := Len;
      return Integer (Len);
   end Write_Nlse;

   function Nlse_Ptr return System.Address is
     (Nlse (Nlse'First)'Address);

   function Nlse_Len return Integer is (Integer (Nlse_Length));

   function Nlse_At (Index : Integer) return Integer is
   begin
      if Index < 0 or else Index >= Nlse_Length then
         return -1;
      end if;
      return Integer (Nlse (Index));
   end Nlse_At;

   function Nlse_Check return Integer is
   begin
      if Nlse_Length = 0 then
         return -1;
      end if;
      return Pocket_Mind.Status_Value
        (Pocket_Mind.Nlse.Check (Nlse, Nlse_Length));
   end Nlse_Check;

   function Write_Gloss return Integer is
      Len : Natural;
   begin
      if not Is_Ready then
         return -1;
      end if;
      Pocket_Mind.Brain.Write_Gloss (W, Gloss, Len);
      Gloss_Length := Len;
      return Integer (Len);
   end Write_Gloss;

   function Gloss_Ptr return System.Address is
     (Gloss (Gloss'First)'Address);

   function Gloss_Len return Integer is (Integer (Gloss_Length));

   function Gloss_Has (Ch : Integer) return Integer is
   begin
      if Ch not in 0 .. 255 or else Gloss_Length = 0 then
         return 0;
      end if;
      for I in 0 .. Gloss_Length - 1 loop
         if Integer (Gloss (I)) = Ch then
            return 1;
         end if;
      end loop;
      return 0;
   end Gloss_Has;

   function Gloss_At (Index : Integer) return Integer is
   begin
      if Index < 0 or else Index >= Gloss_Length then
         return -1;
      end if;
      return Integer (Gloss (Index));
   end Gloss_At;

   function State_Ptr return System.Address is
     (State (State'First)'Address);

   function State_Bytes return Integer is (Pocket_Mind.State_Size);

   function Export_State return Integer is
   begin
      if not Is_Ready then
         return -1;
      end if;
      Pocket_Mind.Brain.Export_State (W, State);
      return Pocket_Mind.State_Size;
   end Export_State;

   function Import_State return Integer is
      Code : Pocket_Mind.Status_Code;
   begin
      Pocket_Mind.Brain.Import_State (W, State, Code);
      if Code = Pocket_Mind.Ok then
         Is_Ready := True;
      end if;
      return Pocket_Mind.Status_Value (Code);
   end Import_State;

   function Hash return Interfaces.Unsigned_32 is
   begin
      if not Is_Ready then
         return 0;
      end if;
      return Pocket_Mind.Brain.Hash (W);
   end Hash;

   function Memory_Score (Index : Integer) return Integer is
   begin
      if not Is_Ready or else Index < 1 then
         return -1;
      end if;
      return Pocket_Mind.Brain.Memory_Score (W, Index);
   end Memory_Score;

   function Memory_Text (Index : Integer) return Integer is
      Len : Integer;
   begin
      if not Is_Ready or else Index < 1 then
         return -1;
      end if;
      Len := Pocket_Mind.Brain.Memory_Len (W, Index);
      if Len <= 0 then
         return Len;
      end if;
      for I in 1 .. Len loop
         Text (I - 1) :=
           Pocket_Mind.U8 (Pocket_Mind.Brain.Memory_Byte (W, Index, I));
      end loop;
      return Len;
   end Memory_Text;

   procedure Load_String (S : String) is
   begin
      pragma Assert (S'Length <= Pocket_Mind.Text_Cap);
      for I in S'Range loop
         Text (I - S'First) :=
           Pocket_Mind.U8 (Character'Pos (S (I)));
      end loop;
   end Load_String;

end Pocket_API;
