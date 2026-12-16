--  SplitMix64. The same seed gives the same stream on every machine.

package Pocket_Mind.Rng
  with Pure
is

   function Next (S : in out U64) return U64;

   function Below (S : in out U64; N : Positive) return Natural
   with Post => Below'Result < N;

end Pocket_Mind.Rng;
