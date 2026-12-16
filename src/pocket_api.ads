--  Integer host ABI. JavaScript copies bytes through the exported buffers.

with System;
with Interfaces;

package Pocket_API is

   procedure Init (Seed : Integer)
   with Export, Convention => C, External_Name => "pm_init";

   function Ready return Integer
   with Export, Convention => C, External_Name => "pm_ready";

   function Text_Ptr return System.Address
   with Export, Convention => C, External_Name => "pm_text_ptr";

   function Text_Cap return Integer
   with Export, Convention => C, External_Name => "pm_text_cap";

   function Observe (Len : Integer) return Integer
   with Export, Convention => C, External_Name => "pm_observe";

   function Note (Len : Integer; Role : Integer) return Integer
   with Export, Convention => C, External_Name => "pm_note";

   function Mark (Len : Integer; Code : Integer) return Integer
   with Export, Convention => C, External_Name => "pm_mark";

   function Train (Steps : Integer) return Integer
   with Export, Convention => C, External_Name => "pm_train";

   function Do_Consolidate return Integer
   with Export, Convention => C, External_Name => "pm_consolidate";

   function Generate (Max_Len : Integer) return Integer
   with Export, Convention => C, External_Name => "pm_generate";

   function Query (Which : Integer) return Integer
   with Export, Convention => C, External_Name => "pm_query";

   function Judge return Integer
   with Export, Convention => C, External_Name => "pm_judge";

   function Write_Nlse return Integer
   with Export, Convention => C, External_Name => "pm_write_nlse";

   function Nlse_Ptr return System.Address
   with Export, Convention => C, External_Name => "pm_nlse_ptr";

   function Nlse_Len return Integer
   with Export, Convention => C, External_Name => "pm_nlse_len";

   function Nlse_At (Index : Integer) return Integer
   with Export, Convention => C, External_Name => "pm_nlse_at";

   function Nlse_Check return Integer
   with Export, Convention => C, External_Name => "pm_nlse_check";

   function Write_Gloss return Integer
   with Export, Convention => C, External_Name => "pm_write_gloss";

   function Gloss_Ptr return System.Address
   with Export, Convention => C, External_Name => "pm_gloss_ptr";

   function Gloss_Len return Integer
   with Export, Convention => C, External_Name => "pm_gloss_len";

   function Gloss_Has (Ch : Integer) return Integer;

   function Gloss_At (Index : Integer) return Integer;

   function State_Ptr return System.Address
   with Export, Convention => C, External_Name => "pm_state_ptr";

   function State_Bytes return Integer
   with Export, Convention => C, External_Name => "pm_state_bytes";

   function Export_State return Integer
   with Export, Convention => C, External_Name => "pm_export_state";

   function Import_State return Integer
   with Export, Convention => C, External_Name => "pm_import_state";

   function Hash return Interfaces.Unsigned_32
   with Export, Convention => C, External_Name => "pm_hash";

   function Memory_Score (Index : Integer) return Integer
   with Export, Convention => C, External_Name => "pm_memory_score";

   function Memory_Text (Index : Integer) return Integer
   with Export, Convention => C, External_Name => "pm_memory_text";

   procedure Load_String (S : String);

end Pocket_API;
