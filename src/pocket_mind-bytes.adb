with Interfaces;
use type Interfaces.Unsigned_16;
use type Interfaces.Unsigned_32;
use type Interfaces.Unsigned_64;

package body Pocket_Mind.Bytes is

   procedure Put_U8 (B : in out Byte_Buf; Cursor : in out Natural; V : U8) is
   begin
      B (Cursor) := V;
      Cursor := Cursor + 1;
   end Put_U8;

   procedure Put_U16 (B : in out Byte_Buf; Cursor : in out Natural; V : U16) is
   begin
      B (Cursor) := U8 (V and 16#FF#);
      B (Cursor + 1) := U8 (Interfaces.Shift_Right (V, 8) and 16#FF#);
      Cursor := Cursor + 2;
   end Put_U16;

   procedure Put_U32 (B : in out Byte_Buf; Cursor : in out Natural; V : U32) is
   begin
      B (Cursor) := U8 (V and 16#FF#);
      B (Cursor + 1) := U8 (Interfaces.Shift_Right (V, 8) and 16#FF#);
      B (Cursor + 2) := U8 (Interfaces.Shift_Right (V, 16) and 16#FF#);
      B (Cursor + 3) := U8 (Interfaces.Shift_Right (V, 24) and 16#FF#);
      Cursor := Cursor + 4;
   end Put_U32;

   procedure Put_U64 (B : in out Byte_Buf; Cursor : in out Natural; V : U64) is
   begin
      for I in 0 .. 7 loop
         B (Cursor + I) :=
           U8 (Interfaces.Shift_Right (V, I * 8) and 16#FF#);
      end loop;
      Cursor := Cursor + 8;
   end Put_U64;

   procedure Put_I32 (B : in out Byte_Buf; Cursor : in out Natural; V : Integer) is
      U : U32;
   begin
      if V < 0 then
         U := U32 (Long_Long_Integer (V) + 2 ** 32);
      else
         U := U32 (V);
      end if;
      Put_U32 (B, Cursor, U);
   end Put_I32;

   function Get_U8 (B : Byte_Buf; Cursor : in out Natural) return U8 is
      V : constant U8 := B (Cursor);
   begin
      Cursor := Cursor + 1;
      return V;
   end Get_U8;

   function Get_U16 (B : Byte_Buf; Cursor : in out Natural) return U16 is
      V : U16;
   begin
      V := U16 (B (Cursor))
        or Interfaces.Shift_Left (U16 (B (Cursor + 1)), 8);
      Cursor := Cursor + 2;
      return V;
   end Get_U16;

   function Get_U32 (B : Byte_Buf; Cursor : in out Natural) return U32 is
      V : U32 := 0;
   begin
      for I in 0 .. 3 loop
         V := V or Interfaces.Shift_Left (U32 (B (Cursor + I)), I * 8);
      end loop;
      Cursor := Cursor + 4;
      return V;
   end Get_U32;

   function Get_U64 (B : Byte_Buf; Cursor : in out Natural) return U64 is
      V : U64 := 0;
   begin
      for I in 0 .. 7 loop
         V := V or Interfaces.Shift_Left (U64 (B (Cursor + I)), I * 8);
      end loop;
      Cursor := Cursor + 8;
      return V;
   end Get_U64;

   function Get_I32 (B : Byte_Buf; Cursor : in out Natural) return Integer is
      U : constant U32 := Get_U32 (B, Cursor);
   begin
      if U >= 2 ** 31 then
         return Integer (Long_Long_Integer (U) - 2 ** 32);
      end if;
      return Integer (U);
   end Get_I32;

end Pocket_Mind.Bytes;
