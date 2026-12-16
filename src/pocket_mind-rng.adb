with Interfaces;
use type Interfaces.Unsigned_64;

package body Pocket_Mind.Rng is

   function Next (S : in out U64) return U64 is
      Z : U64;
   begin
      S := S + 16#9E3779B97F4A7C15#;
      Z := S;
      Z := (Z xor Interfaces.Shift_Right (Z, 30)) * 16#BF58476D1CE4E5B9#;
      Z := (Z xor Interfaces.Shift_Right (Z, 27)) * 16#94D049BB133111EB#;
      return Z xor Interfaces.Shift_Right (Z, 31);
   end Next;

   function Below (S : in out U64; N : Positive) return Natural is
   begin
      return Natural (Next (S) mod U64 (N));
   end Below;

end Pocket_Mind.Rng;
