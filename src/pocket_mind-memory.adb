with Pocket_Mind.Bytes;
use type Pocket_Mind.U8;
use type Pocket_Mind.U16;
use type Pocket_Mind.U32;

package body Pocket_Mind.Memory is

   procedure Wipe (S : in out Slot) is
   begin
      S.Used := False;
      S.Role := 0;
      S.Score := 0;
      S.Mark := 0;
      S.Len := 0;
      S.Text := [others => 0];
      S.Lat := [others => 0];
   end Wipe;

   procedure Clear (B : out Bank) is
   begin
      for I in Mem_Index loop
         Wipe (B.Slots (I));
      end loop;
   end Clear;

   function Prefix_Same (A, B : Slot) return Boolean is
      N : Natural;
   begin
      if (not A.Used) or else (not B.Used) then
         return False;
      end if;
      N := A.Len;
      if B.Len < N then
         N := B.Len;
      end if;
      if N > 12 then
         N := 12;
      end if;
      if N = 0 then
         return False;
      end if;
      for I in 1 .. N loop
         if A.Text (I) /= B.Text (I) then
            return False;
         end if;
      end loop;
      return True;
   end Prefix_Same;

   function Fresh_Score (Len : Natural) return Score_Value is
      Extra : Natural := Len;
   begin
      if Extra > 40 then
         Extra := 40;
      end if;
      return Score_Value (60 + Extra);
   end Fresh_Score;

   procedure Note
     (B    : in out Bank;
      Role : Natural;
      Data : Byte_Buf;
      Lat  : Latent)
   is
      Draft : Slot;
      N     : Natural;
      Found : Natural := 0;
      Free  : Natural := 0;
      Worst : Natural := 0;
      Worst_Score : Natural := Score_Max + 1;
      Sum   : Natural;
      Kept  : Natural;
   begin
      if Data'Length = 0 then
         return;
      end if;
      Wipe (Draft);
      Draft.Used := True;
      if Role = 1 then
         Draft.Role := 1;
      else
         Draft.Role := 0;
      end if;
      N := Data'Length;
      if N > Mem_Text then
         N := Mem_Text;
      end if;
      Draft.Len := N;
      Draft.Score := Fresh_Score (N);
      for I in 1 .. N loop
         Draft.Text (I) := Data (Data'First + I - 1);
      end loop;
      for I in 1 .. Latent_Dim loop
         Draft.Lat (I) := Lat (I);
      end loop;
      for I in Mem_Index loop
         if B.Slots (I).Used and then Prefix_Same (B.Slots (I), Draft) then
            Found := I;
            exit;
         end if;
         if (not B.Slots (I).Used) and then Free = 0 then
            Free := I;
         end if;
         if B.Slots (I).Used and then B.Slots (I).Score < Worst_Score then
            Worst_Score := B.Slots (I).Score;
            Worst := I;
         end if;
      end loop;
      if Found /= 0 then
         Sum := B.Slots (Found).Score + Draft.Score;
         if Sum > Score_Max then
            Sum := Score_Max;
         end if;
         Kept := B.Slots (Found).Mark;
         B.Slots (Found).Score := Score_Value (Sum);
         B.Slots (Found).Role := Draft.Role;
         B.Slots (Found).Len := Draft.Len;
         B.Slots (Found).Text := Draft.Text;
         B.Slots (Found).Lat := Draft.Lat;
         B.Slots (Found).Mark := Kept;
         return;
      end if;
      if Free /= 0 then
         B.Slots (Free) := Draft;
         return;
      end if;
      pragma Assert (Worst in Mem_Index);
      B.Slots (Worst) := Draft;
   end Note;

   procedure Set_Mark
     (B       : in out Bank;
      Data    : Byte_Buf;
      Mark    : Natural;
      Updated : out Boolean)
   is
      Draft : Slot;
      N     : Natural;
      Sum   : Natural;
   begin
      Updated := False;
      if Data'Length = 0 then
         return;
      end if;
      Wipe (Draft);
      Draft.Used := True;
      N := Data'Length;
      if N > Mem_Text then
         N := Mem_Text;
      end if;
      Draft.Len := N;
      for I in 1 .. N loop
         Draft.Text (I) := Data (Data'First + I - 1);
      end loop;
      for I in Mem_Index loop
         if Prefix_Same (B.Slots (I), Draft) then
            B.Slots (I).Mark := Mark;
            if Mark = 1 then
               Sum := B.Slots (I).Score + 80;
               if Sum > Score_Max then
                  Sum := Score_Max;
               end if;
               B.Slots (I).Score := Score_Value (Sum);
            end if;
            Updated := True;
            return;
         end if;
      end loop;
   end Set_Mark;

   procedure Consolidate (B : in out Bank) is
      Next : Natural;
   begin
      for I in Mem_Index loop
         if B.Slots (I).Used then
            Next := B.Slots (I).Score * 3 / 4;
            if Next < 12 then
               Wipe (B.Slots (I));
            else
               B.Slots (I).Score := Score_Value (Next);
            end if;
         end if;
      end loop;
   end Consolidate;

   function Used_Count (B : Bank) return Natural is
      N : Natural := 0;
   begin
      for I in Mem_Index loop
         if B.Slots (I).Used then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Used_Count;

   function Slot_Used (B : Bank; Index : Natural) return Boolean is
     (Index in Mem_Index and then B.Slots (Index).Used);

   function Slot_Score (B : Bank; Index : Natural) return Natural is
     (if Slot_Used (B, Index) then B.Slots (Index).Score else 0);

   function Slot_Role (B : Bank; Index : Natural) return Natural is
     (if Slot_Used (B, Index) then B.Slots (Index).Role else 0);

   function Slot_Mark (B : Bank; Index : Natural) return Natural is
     (if Slot_Used (B, Index) then B.Slots (Index).Mark else 0);

   function Slot_Len (B : Bank; Index : Natural) return Natural is
     (if Slot_Used (B, Index) then B.Slots (Index).Len else 0);

   function Slot_Byte (B : Bank; Index : Natural; Pos : Positive) return U8 is
     (if Slot_Used (B, Index) and then Pos <= B.Slots (Index).Len
      then B.Slots (Index).Text (Pos) else 0);

   function Slot_Lat (B : Bank; Index : Natural; Dim : Positive) return Integer is
     (if Slot_Used (B, Index) then B.Slots (Index).Lat (Dim) else 0);

   procedure Save (B : Bank; Buf : in out Byte_Buf; Cursor : in out Natural) is
   begin
      for I in Mem_Index loop
         if B.Slots (I).Used then
            Bytes.Put_U8 (Buf, Cursor, 1);
         else
            Bytes.Put_U8 (Buf, Cursor, 0);
         end if;
         Bytes.Put_U8 (Buf, Cursor, U8 (B.Slots (I).Role));
         Bytes.Put_U16 (Buf, Cursor, U16 (B.Slots (I).Mark));
         Bytes.Put_U32 (Buf, Cursor, U32 (B.Slots (I).Score));
         Bytes.Put_U32 (Buf, Cursor, U32 (B.Slots (I).Len));
         for J in 1 .. Mem_Text loop
            Bytes.Put_U8 (Buf, Cursor, B.Slots (I).Text (J));
         end loop;
         for J in 1 .. Latent_Dim loop
            Bytes.Put_I32 (Buf, Cursor, B.Slots (I).Lat (J));
         end loop;
      end loop;
   end Save;

   procedure Load
     (B : in out Bank; Buf : Byte_Buf; Cursor : in out Natural; OK : out Boolean)
   is
      Used_B : U8;
      Role_B : U8;
      Pad    : U16;
      Score  : U32;
      Len    : U32;
      Lat_V  : Integer;
   begin
      OK := True;
      for I in Mem_Index loop
         Wipe (B.Slots (I));
         Used_B := Bytes.Get_U8 (Buf, Cursor);
         Role_B := Bytes.Get_U8 (Buf, Cursor);
         Pad := Bytes.Get_U16 (Buf, Cursor);
         Score := Bytes.Get_U32 (Buf, Cursor);
         Len := Bytes.Get_U32 (Buf, Cursor);
         if Pad > 2 or else Used_B > 1 or else Role_B > 1
           or else Score > U32 (Score_Max) or else Len > U32 (Mem_Text)
         then
            OK := False;
            return;
         end if;
         B.Slots (I).Used := Used_B = 1;
         B.Slots (I).Role := Natural (Role_B);
         B.Slots (I).Mark := Natural (Pad);
         B.Slots (I).Score := Score_Value (Score);
         B.Slots (I).Len := Natural (Len);
         for J in 1 .. Mem_Text loop
            B.Slots (I).Text (J) := Bytes.Get_U8 (Buf, Cursor);
         end loop;
         for J in 1 .. Latent_Dim loop
            Lat_V := Bytes.Get_I32 (Buf, Cursor);
            B.Slots (I).Lat (J) := Lat_V;
         end loop;
         if not B.Slots (I).Used then
            Wipe (B.Slots (I));
         end if;
      end loop;
   end Load;

end Pocket_Mind.Memory;
