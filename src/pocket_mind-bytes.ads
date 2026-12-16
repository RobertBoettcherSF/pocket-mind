--  Little-endian writers and readers for the state blob and NLSE files.

package Pocket_Mind.Bytes
  with Pure
is

   procedure Put_U8 (B : in out Byte_Buf; Cursor : in out Natural; V : U8)
   with Pre => Cursor in B'Range;

   procedure Put_U16 (B : in out Byte_Buf; Cursor : in out Natural; V : U16)
   with Pre => Cursor in B'Range and then Cursor + 1 in B'Range;

   procedure Put_U32 (B : in out Byte_Buf; Cursor : in out Natural; V : U32)
   with Pre => Cursor in B'Range and then Cursor + 3 in B'Range;

   procedure Put_U64 (B : in out Byte_Buf; Cursor : in out Natural; V : U64)
   with Pre => Cursor in B'Range and then Cursor + 7 in B'Range;

   procedure Put_I32 (B : in out Byte_Buf; Cursor : in out Natural; V : Integer)
   with Pre => Cursor in B'Range and then Cursor + 3 in B'Range;

   function Get_U8 (B : Byte_Buf; Cursor : in out Natural) return U8
   with Pre => Cursor in B'Range;

   function Get_U16 (B : Byte_Buf; Cursor : in out Natural) return U16
   with Pre => Cursor in B'Range and then Cursor + 1 in B'Range;

   function Get_U32 (B : Byte_Buf; Cursor : in out Natural) return U32
   with Pre => Cursor in B'Range and then Cursor + 3 in B'Range;

   function Get_U64 (B : Byte_Buf; Cursor : in out Natural) return U64
   with Pre => Cursor in B'Range and then Cursor + 7 in B'Range;

   function Get_I32 (B : Byte_Buf; Cursor : in out Natural) return Integer
   with Pre => Cursor in B'Range and then Cursor + 3 in B'Range;

end Pocket_Mind.Bytes;
