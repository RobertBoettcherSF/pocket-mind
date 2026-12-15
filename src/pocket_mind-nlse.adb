with Pocket_Mind.Bytes;
with Pocket_Mind.Crc;
use type Pocket_Mind.U16;
use type Pocket_Mind.U32;

package body Pocket_Mind.Nlse is

   Header_Len : constant := 36;

   function Message_Len (Steps : Positive) return Natural is
     (Header_Len + Steps * (2 + 4 * Latent_Dim) + 4);

   procedure Put_Tag (Buf : in out Byte_Buf; Cursor : in out Natural) is
      Tag : constant String := "pocket-mind";
   begin
      for I in Tag'Range loop
         Bytes.Put_U8 (Buf, Cursor, U8 (Character'Pos (Tag (I))));
      end loop;
      for I in Tag'Length + 1 .. 16 loop
         Bytes.Put_U8 (Buf, Cursor, 0);
      end loop;
   end Put_Tag;

   procedure Encode
     (Steps : Positive;
      Layer : Natural;
      Mant  : Byte_Buf;
      Buf   : out Byte_Buf;
      Len   : out Natural;
      Code  : out Status_Code)
   is
      Cursor   : Natural := 0;
      Need : constant Natural := Message_Len (Steps);
      Sum  : U32;
   begin
      if Need > Buf'Length then
         Len := 0;
         Code := Bad_Length;
         return;
      end if;
      Buf := [others => 0];
      Bytes.Put_U8 (Buf, Cursor, U8 (Character'Pos ('N')));
      Bytes.Put_U8 (Buf, Cursor, U8 (Character'Pos ('L')));
      Bytes.Put_U8 (Buf, Cursor, U8 (Character'Pos ('S')));
      Bytes.Put_U8 (Buf, Cursor, U8 (Character'Pos ('E')));
      Bytes.Put_U16 (Buf, Cursor, 1);
      Bytes.Put_U16 (Buf, Cursor, 0);
      Put_Tag (Buf, Cursor);
      Bytes.Put_U32 (Buf, Cursor, U32 (Layer));
      Bytes.Put_U32 (Buf, Cursor, U32 (Latent_Dim));
      Bytes.Put_U32 (Buf, Cursor, U32 (Steps));
      pragma Assert (Cursor = Header_Len);
      for S in 1 .. Steps loop
         Bytes.Put_U16 (Buf, Cursor, U16 (Nlse_Exp));
         for D in 1 .. Latent_Dim loop
            declare
               Src : constant Natural :=
                 (S - 1) * Latent_Dim * 4 + (D - 1) * 4;
            begin
               for K in 0 .. 3 loop
                  Bytes.Put_U8 (Buf, Cursor, Mant (Src + K));
               end loop;
            end;
         end loop;
      end loop;
      pragma Assert (Cursor = Need - 4);
      Sum := Crc.CRC32 (Buf (0 .. Cursor - 1));
      Bytes.Put_U32 (Buf, Cursor, Sum);
      pragma Assert (Cursor = Need);
      Len := Need;
      Code := Ok;
   end Encode;

   function Check (Buf : Byte_Buf; Len : Natural) return Status_Code is
      Cursor    : Natural := 0;
      Magic : U32;
      Ver   : U16;
      Flags : U16;
      Layer : U32;
      Dim   : U32;
      Steps : U32;
      Exp   : U16;
      Mant  : Integer;
      Need  : Natural;
      Sum   : U32;
      Got   : U32;
   begin
      if Len < Header_Len + 4 then
         return Bad_Length;
      end if;
      Magic := Bytes.Get_U32 (Buf, Cursor);
      if Magic /= 16#4553_4C4E# then
         return Bad_Magic;
      end if;
      Ver := Bytes.Get_U16 (Buf, Cursor);
      Flags := Bytes.Get_U16 (Buf, Cursor);
      if Ver /= 1 then
         return Bad_Version;
      end if;
      if Flags /= 0 then
         return Bad_Range;
      end if;
      Cursor := Cursor + 16;
      Layer := Bytes.Get_U32 (Buf, Cursor);
      Dim := Bytes.Get_U32 (Buf, Cursor);
      Steps := Bytes.Get_U32 (Buf, Cursor);
      pragma Unreferenced (Layer);
      if Dim /= U32 (Latent_Dim) or else Steps < 1
        or else Steps > U32 (Max_Steps)
      then
         return Bad_Range;
      end if;
      Need := Message_Len (Positive (Steps));
      if Len /= Need then
         return Bad_Length;
      end if;
      Sum := Crc.CRC32 (Buf (0 .. Len - 5));
      for S in 1 .. Positive (Steps) loop
         Exp := Bytes.Get_U16 (Buf, Cursor);
         if Integer (Exp) /= Nlse_Exp and then Exp < 16#8000# then
            return Bad_Range;
         end if;
         if Exp >= 16#8000# then
            return Bad_Range;
         end if;
         for D in 1 .. Latent_Dim loop
            Mant := Bytes.Get_I32 (Buf, Cursor);
            if Mant not in -2 ** 30 .. 2 ** 30 then
               return Bad_Range;
            end if;
            pragma Unreferenced (D);
         end loop;
      end loop;
      Got := Bytes.Get_U32 (Buf, Cursor);
      if Got /= Sum then
         return Bad_Checksum;
      end if;
      return Ok;
   end Check;

end Pocket_Mind.Nlse;
