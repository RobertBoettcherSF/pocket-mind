--  Native smoke. The call order through the hash line matches tests/wasm_hash.mjs.

with Ada.Command_Line;
with Ada.Streams.Stream_IO;
with Ada.Text_IO;
with Pocket_API;
with Pocket_Mind;
with Pocket_Mind.Crc;

procedure Smoke is
   Sample : constant String := "banana banana banana banana";

   procedure Put_Num (V : Pocket_Mind.U32) is
      use Ada.Text_IO;
      use type Pocket_Mind.U32;
      Digs : String (1 .. 10);
      N    : Pocket_Mind.U32 := V;
      L    : Natural := 0;
   begin
      if N = 0 then
         Put ("0");
         return;
      end if;
      while N > 0 loop
         L := L + 1;
         Digs (L) := Character'Val (48 + Natural (N mod 10));
         N := N / 10;
      end loop;
      for I in reverse 1 .. L loop
         Put (Digs (I));
      end loop;
   end Put_Num;

   procedure Line (Name : String; V : Integer) is
   begin
      Ada.Text_IO.Put (Name);
      Ada.Text_IO.Put (" ");
      Ada.Text_IO.Put_Line (Integer'Image (V));
   end Line;

   procedure Run_Phrase (Times : Positive) is
      Done : Natural := 0;
   begin
      while Done < Times loop
         Pocket_API.Load_String (Sample);
         pragma Assert (Pocket_API.Observe (Sample'Length) = 0);
         pragma Assert (Pocket_API.Train (Sample'Length) > 0);
         Done := Done + 1;
      end loop;
   end Run_Phrase;

   L1, L2 : Integer;
   H1, H2 : Pocket_Mind.U32;
   use type Pocket_Mind.U32;
   Code   : Integer;
begin
   declare
      B : Pocket_Mind.Byte_Buf (0 .. 8);
      S : constant String := "123456789";
   begin
      for I in S'Range loop
         B (I - 1) := Pocket_Mind.U8 (Character'Pos (S (I)));
      end loop;
      pragma Assert (Pocket_Mind.Crc.CRC32 (B) = 16#CBF43926#);
   end;

   Pocket_API.Init (1);
   Pocket_API.Load_String (Sample);
   pragma Assert (Pocket_API.Observe (Sample'Length) = 0);
   pragma Assert (Pocket_API.Note (Sample'Length, 0) = 0);
   L1 := Pocket_API.Train (Sample'Length);
   Pocket_API.Load_String (Sample);
   pragma Assert (Pocket_API.Observe (Sample'Length) = 0);
   pragma Assert (Pocket_API.Note (Sample'Length, 0) = 0);
   L2 := Pocket_API.Train (Sample'Length);
   Line ("loss1", L1);
   Line ("loss2", L2);
   pragma Assert (L1 > 0 and then L2 > 0 and then L2 < L1);
   pragma Assert (Pocket_API.Do_Consolidate = 0);
   Run_Phrase (6);
   Line ("live", Pocket_API.Query (2));
   Line ("mem", Pocket_API.Query (3));
   pragma Assert (Pocket_API.Query (2) > 4);
   pragma Assert (Pocket_API.Query (3) >= 1);
   H1 := Pocket_API.Hash;
   Ada.Text_IO.Put ("hash ");
   Put_Num (H1);
   Ada.Text_IO.New_Line;
   Code := Pocket_API.Write_Nlse;
   pragma Assert (Code > 40);
   pragma Assert (Pocket_API.Nlse_At (0) = Character'Pos ('N'));
   pragma Assert (Pocket_API.Nlse_At (1) = Character'Pos ('L'));
   pragma Assert (Pocket_API.Nlse_At (2) = Character'Pos ('S'));
   pragma Assert (Pocket_API.Nlse_At (3) = Character'Pos ('E'));
   pragma Assert (Pocket_API.Nlse_Check = 0);
   if Ada.Command_Line.Argument_Count >= 1 then
      declare
         use Ada.Streams.Stream_IO;
         F : File_Type;
      begin
         Create (F, Out_File, Ada.Command_Line.Argument (1));
         for I in 0 .. Code - 1 loop
            Character'Write (Stream (F), Character'Val (Pocket_API.Nlse_At (I)));
         end loop;
         Close (F);
      end;
   end if;
   pragma Assert (Pocket_API.Export_State = Pocket_Mind.State_Size);
   Pocket_API.Init (9);
   pragma Assert (Pocket_API.Import_State = 0);
   H2 := Pocket_API.Hash;
   pragma Assert (H1 = H2);
   pragma Assert (Pocket_API.Write_Gloss > 10);
   pragma Assert (Pocket_API.Generate (40) = 40);
   Pocket_API.Load_String ("I am stuck");
   pragma Assert (Pocket_API.Note (10, 0) = 0);
   pragma Assert (Pocket_API.Judge = 4);
   declare
      function Has (A, B, C : Character) return Boolean is
         N : constant Integer := Pocket_API.Gloss_Len;
      begin
         if N < 3 then
            return False;
         end if;
         for I in 0 .. N - 3 loop
            if Character'Val (Pocket_API.Gloss_At (I)) = A
              and then Character'Val (Pocket_API.Gloss_At (I + 1)) = B
              and then Character'Val (Pocket_API.Gloss_At (I + 2)) = C
            then
               return True;
            end if;
         end loop;
         return False;
      end Has;
   begin
      Pocket_API.Load_String (Sample);
      pragma Assert (Pocket_API.Mark (Sample'Length, 1) = 0);
      pragma Assert (Pocket_API.Write_Gloss > 10);
      pragma Assert (Has ('+', ' ', 'u'));
      pragma Assert (Pocket_API.Mark (Sample'Length, 2) = 0);
      pragma Assert (Pocket_API.Write_Gloss > 10);
      pragma Assert (Has ('-', ' ', 'u'));
      pragma Assert (not Has ('+', ' ', 'u'));
      pragma Assert (Pocket_API.Mark (Sample'Length, 3) = 0);
      pragma Assert (Pocket_API.Write_Gloss > 10);
      pragma Assert (Has ('!', ' ', 'u'));
      pragma Assert (not Has ('+', ' ', 'u'));
      pragma Assert (not Has ('-', ' ', 'u'));
      pragma Assert (Pocket_API.Mark (Sample'Length, 0) = 0);
      pragma Assert (Pocket_API.Write_Gloss > 10);
      pragma Assert (not Has ('+', ' ', 'u'));
      pragma Assert (not Has ('-', ' ', 'u'));
      pragma Assert (not Has ('!', ' ', 'u'));
   end;
   Ada.Text_IO.Put_Line ("smoke ok");
end Smoke;
