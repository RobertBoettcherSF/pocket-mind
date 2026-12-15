--  Write and check an NLSE v1 message (neuralese-ada docs/FORMAT.md).
--  One exponent per step, CRC-32 over every preceding byte.

package Pocket_Mind.Nlse is

   Max_Steps : constant := Mem_Cap;

   procedure Encode
     (Steps : Positive;
      Layer : Natural;
      Mant  : Byte_Buf;
      Buf   : out Byte_Buf;
      Len   : out Natural;
      Code  : out Status_Code)
   with
     Pre =>
       Steps <= Max_Steps
       and then Mant'Length = Steps * Latent_Dim * 4
       and then Buf'Length >= Nlse_Cap
       and then Buf'First = 0
       and then Mant'First = 0;

   function Check (Buf : Byte_Buf; Len : Natural) return Status_Code
   with Pre => Buf'First = 0 and then Len <= Buf'Length;

end Pocket_Mind.Nlse;
