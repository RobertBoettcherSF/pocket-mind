with Interfaces;
use type Interfaces.Unsigned_32;

package body Pocket_Mind.Crc is

   function CRC32 (B : Byte_Buf) return U32 is
      C : U32 := 16#FFFF_FFFF#;
   begin
      for I in B'Range loop
         C := C xor U32 (B (I));
         for Bit in 1 .. 8 loop
            if (C and 1) = 1 then
               C := Interfaces.Shift_Right (C, 1) xor 16#EDB88320#;
            else
               C := Interfaces.Shift_Right (C, 1);
            end if;
         end loop;
      end loop;
      return not C;
   end CRC32;

end Pocket_Mind.Crc;
