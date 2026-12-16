--  Fixed memory slots. A repeated prefix raises the score. Consolidate decays it.

package Pocket_Mind.Memory is

   type Latent is array (1 .. Latent_Dim) of Integer;

   type Bank is private;

   procedure Clear (B : out Bank);

   procedure Note
     (B    : in out Bank;
      Role : Natural;
      Data : Byte_Buf;
      Lat  : Latent);

   --  Mark is 0 none, 1 liked, 2 disliked, 3 reported. A repeat of the same
   --  note keeps the mark already stored. Set_Mark changes it and, for a
   --  like, raises the score. Updated is false when no slot shares the
   --  note's prefix.
   procedure Set_Mark
     (B       : in out Bank;
      Data    : Byte_Buf;
      Mark    : Natural;
      Updated : out Boolean)
   with Pre => Mark <= 3;

   procedure Consolidate (B : in out Bank);

   function Used_Count (B : Bank) return Natural;

   function Slot_Used (B : Bank; Index : Natural) return Boolean;

   function Slot_Score (B : Bank; Index : Natural) return Natural;

   function Slot_Role (B : Bank; Index : Natural) return Natural;

   function Slot_Mark (B : Bank; Index : Natural) return Natural;

   function Slot_Len (B : Bank; Index : Natural) return Natural;

   function Slot_Byte (B : Bank; Index : Natural; Pos : Positive) return U8
   with Pre => Pos <= Mem_Text;

   function Slot_Lat (B : Bank; Index : Natural; Dim : Positive) return Integer
   with Pre => Dim <= Latent_Dim;

   procedure Save (B : Bank; Buf : in out Byte_Buf; Cursor : in out Natural)
   with Pre => Cursor >= Buf'First;

   procedure Load
     (B : in out Bank; Buf : Byte_Buf; Cursor : in out Natural; OK : out Boolean)
   with Pre => Cursor >= Buf'First;

private

   type Text_T is array (1 .. Mem_Text) of U8;

   type Slot is record
      Used  : Boolean := False;
      Role  : Natural := 0;
      Score : Score_Value := 0;
      Mark  : Natural := 0;
      Len   : Natural := 0;
      Text  : Text_T := [others => 0];
      Lat   : Latent := [others => 0];
   end record;

   type Slot_Array is array (Mem_Index) of Slot;

   type Bank is record
      Slots : Slot_Array;
   end record;

end Pocket_Mind.Memory;
