--  One Pocket Mind world: the net, the ring of text, memory and prompt weights.
--  Callers pass the world in. The browser keeps a single world in Pocket_API.

with Pocket_Mind.Net;
with Pocket_Mind.Memory;

package Pocket_Mind.Brain is

   type World is private;

   procedure Init (W : out World; Seed : U64);

   procedure Observe (W : in out World; Data : Byte_Buf);

   procedure Note (W : in out World; Role : Natural; Data : Byte_Buf);

   procedure Set_Mark
     (W : in out World; Data : Byte_Buf; Mark : Natural; Updated : out Boolean)
   with Pre => Mark <= 3;

   function Train (W : in out World; Steps : Natural) return Integer;

   procedure Consolidate (W : in out World);

   procedure Generate
     (W : in out World; Max_Len : Natural; Buf : out Byte_Buf; Len : out Natural)
   with Pre => Buf'First = 0 and then Buf'Length > 0;

   function Query (W : World; Which : Integer) return Integer;

   function Judge (W : World) return Natural;

   procedure Write_Nlse
     (W : World; Buf : out Byte_Buf; Len : out Natural; Code : out Status_Code)
   with Pre => Buf'First = 0 and then Buf'Length >= Nlse_Cap;

   procedure Write_Gloss (W : World; Buf : out Byte_Buf; Len : out Natural)
   with Pre => Buf'First = 0 and then Buf'Length >= Gloss_Cap;

   procedure Export_State (W : World; Buf : out Byte_Buf)
   with Pre => Buf'First = 0 and then Buf'Length >= State_Size;

   procedure Import_State
     (W : in out World; Buf : Byte_Buf; Code : out Status_Code)
   with Pre => Buf'First = 0;

   function Hash (W : World) return U32;

   function Memory_Score (W : World; Index : Natural) return Integer;

   function Memory_Role (W : World; Index : Natural) return Integer;

   function Memory_Len (W : World; Index : Natural) return Integer;

   function Memory_Byte (W : World; Index : Natural; Pos : Positive) return Integer;

private

   type Ring_T is array (0 .. Ring_Cap - 1) of Symbol;
   type Note_T is array (0 .. Text_Cap - 1) of U8;

   type World is record
      Model     : Net.Net;
      Mem       : Memory.Bank;
      Seed      : U64 := 1;
      Steps     : Counter := 0;
      Loss      : Natural := 5_000;
      Sat       : Counter := 0;
      Chars     : Counter := 0;
      Best      : Natural := 5_000;
      Since     : Counter := 0;
      Ring      : Ring_T := [others => 0];
      Ring_Len  : Natural := 0;
      Ring_At   : Natural := 0;
      Last      : Symbol := 0;
      P_Mem     : Natural := 40;
      P_Rec     : Natural := 60;
      P_Tiny    : Natural := 30;
      P_Brief   : Natural := 50;
      Note      : Note_T := [others => 0];
      Note_Len  : Natural := 0;
   end record;

end Pocket_Mind.Brain;
