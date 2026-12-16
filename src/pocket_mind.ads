--  Pocket Mind: shared bounds for the tiny model, memory and Neuralese export.
--  Plain Ada, no heap. Values that must match on native and wasm are integers.

with Interfaces;

package Pocket_Mind
  with Pure
is

   Core_Version : constant := 1;

   Vocab      : constant := 96;    --  0 = other, 1 .. 95 = ASCII 32 .. 126
   Hidden_Max : constant := 16;
   Live_Min   : constant := 4;
   Grow_Every : constant := 100;   --  completed train steps per +2 live units
   Ring_Cap   : constant := 1024;
   Mem_Cap    : constant := 24;
   Mem_Text   : constant := 72;
   Latent_Dim : constant := 16;
   Text_Cap   : constant := 2048;
   Gloss_Cap  : constant := 4096;
   Nlse_Cap   : constant := 4096;
   Score_Max  : constant := 10_000;
   Loss_Max   : constant := 20_000;
   Counter_Max : constant := 1_000_000_000;

   Frac       : constant := 256;   --  Q8: 256 means 1.0
   Act_Bound  : constant := 256;
   Weight_Bound : constant := 4_096;
   Nlse_Exp   : constant := 8;     --  file value = mantissa / 256

   Header_Bytes : constant := 80;
   Ring_Bytes   : constant := Ring_Cap;
   Note_Bytes   : constant := Text_Cap;
   Weight_Bytes : constant :=
     (Vocab * Hidden_Max * 4) * 2
     + (Hidden_Max * Hidden_Max * 4)
     + (Hidden_Max * 4) * 2
     + (Vocab * 4);
   Slot_Bytes : constant := 12 + Mem_Text + Latent_Dim * 4;
   Mem_Bytes  : constant := Mem_Cap * Slot_Bytes;
   State_Size : constant :=
     Header_Bytes + Ring_Bytes + Note_Bytes + Weight_Bytes + Mem_Bytes + 4;

   subtype Symbol is Natural range 0 .. Vocab - 1;
   subtype Hidden_Index is Positive range 1 .. Hidden_Max;
   subtype Live_Count is Positive range Live_Min .. Hidden_Max;
   subtype Mem_Index is Positive range 1 .. Mem_Cap;
   subtype Weight is Integer range -Weight_Bound .. Weight_Bound;
   subtype Act is Integer range -Act_Bound .. Act_Bound;
   subtype Loss_Milli is Natural range 0 .. Loss_Max;
   subtype Score_Value is Natural range 0 .. Score_Max;
   subtype Counter is Natural range 0 .. Counter_Max;

   subtype U8 is Interfaces.Unsigned_8;
   subtype U16 is Interfaces.Unsigned_16;
   subtype U32 is Interfaces.Unsigned_32;
   subtype U64 is Interfaces.Unsigned_64;

   type Byte_Buf is array (Natural range <>) of U8;

   type Status_Code is
     (Ok, Empty, Bad_Length, Bad_Range, Bad_Checksum, Bad_Magic, Bad_Version);

   function To_Symbol (B : Natural) return Symbol is
     (if B in 32 .. 126 then B - 31 else 0);

   function From_Symbol (S : Symbol) return U8 is
     (if S = 0 then U8 (Character'Pos ('?')) else U8 (S + 31));

   function Status_Value (S : Status_Code) return Integer is
     (case S is
        when Ok            => 0,
        when Empty         => 1,
        when Bad_Length    => 2,
        when Bad_Range     => 3,
        when Bad_Checksum  => 4,
        when Bad_Magic     => 5,
        when Bad_Version   => 6);

end Pocket_Mind;
