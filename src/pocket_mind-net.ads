--  Tiny character network: one recurrent layer and a softmax output.
--  Training is one step of integer gradient descent. No heap, no floats.

package Pocket_Mind.Net is

   type Net is private;

   procedure Init (N : in out Net; Seed : U64);

   procedure Set_Live (N : in out Net; Steps : Natural)
   with Post => Live_Now (N) in Live_Min .. Hidden_Max;

   function Live_Now (N : Net) return Positive;

   procedure Step
     (N      : in out Net;
      Prev   : Symbol;
      Target : Symbol;
      Loss   : out Loss_Milli;
      Sat    : in out Counter);

   function Argmax (N : Net) return Symbol;

   --  Greedy symbol. After two copies of Prev in a row, the next-best symbol.
   function Choose (N : Net; Prev : Symbol; Run : Natural) return Symbol;

   procedure Forward (N : in out Net; Prev : Symbol);

   function Hidden (N : Net; I : Hidden_Index) return Act;

   --  State blob field order is fixed. See Pocket_Mind.Brain.
   procedure Save_Weights (N : Net; B : in out Byte_Buf; Cursor : in out Natural)
   with Pre => Cursor >= B'First;

   procedure Load_Weights
     (N : in out Net; B : Byte_Buf; Cursor : in out Natural; OK : out Boolean)
   with Pre => Cursor >= B'First;

private

   type In_Mat is array (Symbol, Hidden_Index) of Weight;
   type Rec_Mat is array (Hidden_Index, Hidden_Index) of Weight;
   type H_Vec is array (Hidden_Index) of Weight;
   type A_Vec is array (Hidden_Index) of Act;
   type Out_Mat is array (Symbol, Hidden_Index) of Weight;
   type O_Vec is array (Symbol) of Weight;

   type Net is record
      W_In  : In_Mat := [others => [others => 0]];
      W_Rec : Rec_Mat := [others => [others => 0]];
      B_H   : H_Vec := [others => 0];
      W_Out : Out_Mat := [others => [others => 0]];
      B_Out : O_Vec := [others => 0];
      H     : A_Vec := [others => 0];
      Live  : Live_Count := Live_Min;
   end record;

end Pocket_Mind.Net;
