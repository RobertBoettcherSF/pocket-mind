--  CRC-32, IEEE 802.3, the same polynomial zlib uses for NLSE trailers.

package Pocket_Mind.Crc
  with Pure
is

   function CRC32 (B : Byte_Buf) return U32;

end Pocket_Mind.Crc;
