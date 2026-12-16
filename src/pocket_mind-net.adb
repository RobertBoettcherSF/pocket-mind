with Pocket_Mind.Rng;
with Pocket_Mind.Bytes;
use type Pocket_Mind.U64;

package body Pocket_Mind.Net is

   Lr_Bias : constant := 64;
   Lr_W    : constant := 4;

   --  round(1024 * exp(-i/4)) for i = 0 .. 32. Past that the weight is 0.
   Exp_Last : constant := 32;
   type Exp_Table_T is array (0 .. Exp_Last) of Natural;
   Exp_Table : constant Exp_Table_T :=
     [1024, 797, 621, 484, 377, 293, 228, 178, 139, 108, 84, 65, 51, 40, 31,
      24, 19, 15, 11, 9, 7, 5, 4, 3, 3, 2, 2, 1, 1, 1, 1, 0, 0];

   --  -1000 * ln(max(p, 1) / 1000) at p = 0, 50, ... 1000 milli.
   type Log_Table_T is array (0 .. 20) of Natural;
   Log_Table : constant Log_Table_T :=
     [6908, 2996, 2303, 1897, 1609, 1386, 1204, 1050, 916, 799, 693, 598, 511,
      431, 357, 288, 223, 163, 105, 51, 0];

   function Live_Now (N : Net) return Positive is (N.Live);

   function Neg_Log (P : Natural) return Natural is
      Cap    : constant Natural := (if P > 1_000 then 1_000 else P);
      Bucket : constant Natural := Cap / 50;
      Frac   : constant Natural := Cap mod 50;
      A      : Natural;
      Bv     : Natural;
      Mixed  : Integer;
   begin
      if Bucket >= 20 then
         return Log_Table (20);
      end if;
      A := Log_Table (Bucket);
      Bv := Log_Table (Bucket + 1);
      Mixed := Integer (A) + (Integer (Bv) - Integer (A)) * Integer (Frac) / 50;
      pragma Assert (Mixed >= 0 and then Mixed <= Loss_Max);
      return Natural (Mixed);
   end Neg_Log;

   function Soft_Weight (Gap : Natural) return Natural is
      Bucket : constant Natural := Gap / 16;
   begin
      if Bucket > Exp_Last then
         return 0;
      end if;
      return Exp_Table (Bucket);
   end Soft_Weight;

   function Squash (Acc : Integer) return Act is
   begin
      if Acc > 2_048 then
         return Act_Bound;
      elsif Acc < -2_048 then
         return -Act_Bound;
      end if;
      return Act (Acc / 8);
   end Squash;

   procedure Store
     (W : in out Weight; Proposed : Long_Long_Integer; Sat : in out Counter)
   is
   begin
      if Proposed < Long_Long_Integer (Weight'First)
        or else Proposed > Long_Long_Integer (Weight'Last)
      then
         if Sat < Counter'Last then
            Sat := Sat + 1;
         end if;
         return;
      end if;
      W := Weight (Proposed);
   end Store;

   function Small (S : in out U64) return Weight is
      V : constant Natural := Rng.Below (S, 17);
   begin
      return Weight (Integer (V) - 8);
   end Small;

   procedure Init (N : in out Net; Seed : U64) is
      S : U64 := Seed;
   begin
      if S = 0 then
         S := 1;
      end if;
      for C in Symbol loop
         for J in Hidden_Index loop
            N.W_In (C, J) := Small (S);
            N.W_Out (C, J) := 0;
         end loop;
      end loop;
      for I in Hidden_Index loop
         for J in Hidden_Index loop
            N.W_Rec (I, J) := Small (S);
         end loop;
         N.B_H (I) := 0;
         N.H (I) := 0;
      end loop;
      for C in Symbol loop
         N.B_Out (C) := 0;
      end loop;
      N.Live := Live_Min;
   end Init;

   procedure Set_Live (N : in out Net; Steps : Natural) is
      Extra : constant Natural := Steps / Grow_Every;
      Live  : Natural := Live_Min + Extra * 2;
   begin
      if Live > Hidden_Max then
         Live := Hidden_Max;
      end if;
      pragma Assert (Live in Live_Min .. Hidden_Max);
      N.Live := Live_Count (Live);
   end Set_Live;

   procedure Forward (N : in out Net; Prev : Symbol) is
      New_H : A_Vec := [others => 0];
      Acc   : Integer;
   begin
      for I in 1 .. N.Live loop
         Acc := Integer (N.B_H (I)) + Integer (N.W_In (Prev, I));
         for J in 1 .. N.Live loop
            Acc := Acc + Integer (N.W_Rec (I, J)) * Integer (N.H (J)) / Frac;
         end loop;
         New_H (I) := Squash (Acc);
      end loop;
      N.H := New_H;
   end Forward;

   function Logit (N : Net; C : Symbol) return Integer is
      V : Integer := Integer (N.B_Out (C));
   begin
      for J in 1 .. N.Live loop
         V := V + Integer (N.W_Out (C, J)) * Integer (N.H (J)) / Frac;
      end loop;
      return V;
   end Logit;

   function Argmax (N : Net) return Symbol is
     (Choose (N, 0, 0));

   function Choose (N : Net; Prev : Symbol; Run : Natural) return Symbol is
      Best_C   : Symbol := 0;
      Best_L   : Integer := Integer'First;
      Second_C : Symbol := 0;
      Second_L : Integer := Integer'First;
      L        : Integer;
   begin
      for C in Symbol loop
         L := Logit (N, C);
         if L > Best_L then
            Second_L := Best_L;
            Second_C := Best_C;
            Best_L := L;
            Best_C := C;
         elsif L > Second_L then
            Second_L := L;
            Second_C := C;
         end if;
      end loop;
      if Run >= 2 and then Best_C = Prev then
         return Second_C;
      end if;
      return Best_C;
   end Choose;

   procedure Step
     (N      : in out Net;
      Prev   : Symbol;
      Target : Symbol;
      Loss   : out Loss_Milli;
      Sat    : in out Counter)
   is
      type Wt_Arr is array (Symbol) of Natural;
      Wt    : Wt_Arr := [others => 0];
      Log   : array (Symbol) of Integer := [others => 0];
      Max_L : Integer := Integer'First;
      Sum_W : Natural := 0;
      P_Mil : Natural;
      Err   : Integer;
      Prop  : Long_Long_Integer;
   begin
      Forward (N, Prev);
      for C in Symbol loop
         Log (C) := Logit (N, C);
         if Log (C) > Max_L then
            Max_L := Log (C);
         end if;
      end loop;
      for C in Symbol loop
         pragma Assert (Max_L >= Log (C));
         Wt (C) := Soft_Weight (Natural (Max_L - Log (C)));
         Sum_W := Sum_W + Wt (C);
      end loop;
      pragma Assert (Sum_W > 0);
      P_Mil := Wt (Target) * 1_000 / Sum_W;
      Loss := Loss_Milli (Neg_Log (P_Mil));
      for C in Symbol loop
         Err := Integer (Wt (C) * 1_024 / Sum_W);
         if C = Target then
            Err := Err - 1_024;
         end if;
         Prop := Long_Long_Integer (N.B_Out (C))
           - Long_Long_Integer (Err) * Lr_Bias / 1_024;
         Store (N.B_Out (C), Prop, Sat);
         for J in 1 .. N.Live loop
            Prop := Long_Long_Integer (N.W_Out (C, J))
              - Long_Long_Integer (Err) * Long_Long_Integer (N.H (J))
                * Lr_W / 1_024 / Long_Long_Integer (Frac);
            Store (N.W_Out (C, J), Prop, Sat);
         end loop;
      end loop;
   end Step;

   function Hidden (N : Net; I : Hidden_Index) return Act is (N.H (I));

   procedure Save_Weights (N : Net; B : in out Byte_Buf; Cursor : in out Natural) is
   begin
      for C in Symbol loop
         for J in Hidden_Index loop
            Bytes.Put_I32 (B, Cursor, Integer (N.W_In (C, J)));
         end loop;
      end loop;
      for I in Hidden_Index loop
         for J in Hidden_Index loop
            Bytes.Put_I32 (B, Cursor, Integer (N.W_Rec (I, J)));
         end loop;
      end loop;
      for I in Hidden_Index loop
         Bytes.Put_I32 (B, Cursor, Integer (N.B_H (I)));
      end loop;
      for C in Symbol loop
         for J in Hidden_Index loop
            Bytes.Put_I32 (B, Cursor, Integer (N.W_Out (C, J)));
         end loop;
      end loop;
      for C in Symbol loop
         Bytes.Put_I32 (B, Cursor, Integer (N.B_Out (C)));
      end loop;
      for I in Hidden_Index loop
         Bytes.Put_I32 (B, Cursor, Integer (N.H (I)));
      end loop;
   end Save_Weights;

   procedure Load_Weights
     (N : in out Net; B : Byte_Buf; Cursor : in out Natural; OK : out Boolean)
   is
      V : Integer;
   begin
      OK := True;
      for C in Symbol loop
         for J in Hidden_Index loop
            V := Bytes.Get_I32 (B, Cursor);
            if V not in Weight then
               OK := False;
               return;
            end if;
            N.W_In (C, J) := Weight (V);
         end loop;
      end loop;
      for I in Hidden_Index loop
         for J in Hidden_Index loop
            V := Bytes.Get_I32 (B, Cursor);
            if V not in Weight then
               OK := False;
               return;
            end if;
            N.W_Rec (I, J) := Weight (V);
         end loop;
      end loop;
      for I in Hidden_Index loop
         V := Bytes.Get_I32 (B, Cursor);
         if V not in Weight then
            OK := False;
            return;
         end if;
         N.B_H (I) := Weight (V);
      end loop;
      for C in Symbol loop
         for J in Hidden_Index loop
            V := Bytes.Get_I32 (B, Cursor);
            if V not in Weight then
               OK := False;
               return;
            end if;
            N.W_Out (C, J) := Weight (V);
         end loop;
      end loop;
      for C in Symbol loop
         V := Bytes.Get_I32 (B, Cursor);
         if V not in Weight then
            OK := False;
            return;
         end if;
         N.B_Out (C) := Weight (V);
      end loop;
      for I in Hidden_Index loop
         V := Bytes.Get_I32 (B, Cursor);
         if V not in Act then
            OK := False;
            return;
         end if;
         N.H (I) := Act (V);
      end loop;
   end Load_Weights;

end Pocket_Mind.Net;
