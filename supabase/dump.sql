-- Archive dump made 2026-12-04 14:23 UTC
-- Your schemas, tables, functions, policies, triggers, grants and rows, plus storage bucket settings and policies.
-- No user accounts, no keys, no photo files. Email columns are replaced with placeholders.
begin;
set local check_function_bodies = off;
set local search_path = public, extensions;

create extension if not exists pgcrypto with schema extensions;
create extension if not exists "uuid-ossp" with schema extensions;

CREATE OR REPLACE FUNCTION public.entry_tags_ok(tags text[])
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select coalesce(bool_and(char_length(trim(tag)) between 1 and 20), true)
  from unnest(tags) as tag
$function$
;

CREATE OR REPLACE FUNCTION public.entries_lock_created_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if tg_op = 'INSERT' then
    new.created_at := now();
  else
    new.created_at := old.created_at;
  end if;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.entries_lock_slug()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if new.slug is distinct from old.slug then
    raise exception 'An entry''s slug cannot be changed'
      using errcode = 'check_violation';
  end if;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1 from public.admins where user_id = (select auth.uid())
  )
$function$
;

CREATE OR REPLACE FUNCTION public.is_reviewer()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (select 1 from public.reviewers where user_id = (select auth.uid()));
$function$
;

CREATE OR REPLACE FUNCTION public.entries_lock_owner()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if new.owner is distinct from old.owner then
    raise exception 'An entry''s owner cannot be changed'
      using errcode = 'check_violation';
  end if;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.photo_in_use(object_name text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1 from public.entries
    where photo = 'https://zyagffedggxyyalatuwn.supabase.co/storage/v1/object/public/photos/' || object_name
  )
$function$
;

CREATE OR REPLACE FUNCTION public.entries_photo_own_folder()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  prefix constant text := 'https://zyagffedggxyyalatuwn.supabase.co/storage/v1/object/public/photos/';
begin
  if tg_op = 'UPDATE' then
    if new.photo is not distinct from old.photo then
      return new;
    end if;
  end if;
  if auth.uid() is not null
     and left(new.photo, char_length(prefix)) = prefix
     and split_part(substr(new.photo, char_length(prefix) + 1), '/', 1) <> auth.uid()::text then
    raise exception 'A new photo must be one you uploaded'
      using errcode = 'check_violation';
  end if;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.entries_lock_id()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if new.id is distinct from old.id then
    raise exception 'An entry''s id cannot be changed'
      using errcode = 'check_violation';
  end if;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.review_entry(entry_id uuid, decision text, note text DEFAULT NULL::text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not public.is_reviewer() then
    return false;
  end if;
  if decision not in ('published', 'returned') then
    return false;
  end if;
  update public.entries
    set status = decision,
        review_note = case when decision = 'returned' then note else null end
    where id = entry_id and status = 'pending';
  return found;
end;
$function$
;

create table public.entries (
  id uuid default gen_random_uuid() not null,
  created_at timestamp with time zone default now() not null,
  owner uuid not null,
  slug text not null,
  title text not null,
  khmer_term text not null,
  category text not null,
  description text not null,
  flavor_profile text[] default '{}'::text[] not null,
  photo text not null,
  photo_note text,
  how_made text,
  what_used_for text,
  how_recipes_vary text,
  source_credit text,
  status text default 'pending'::text not null,
  review_note text,
  constraint entries_pkey PRIMARY KEY (id),
  constraint entries_slug_key UNIQUE (slug)
);

create table public.admins (
  user_id uuid not null,
  constraint admins_pkey PRIMARY KEY (user_id)
);

create table public.reviewers (
  user_id uuid not null,
  constraint reviewers_pkey PRIMARY KEY (user_id)
);

insert into public.entries (id, created_at, owner, slug, title, khmer_term, category, description, flavor_profile, photo, photo_note, how_made, what_used_for, how_recipes_vary, source_credit, status, review_note) overriding system value select id, created_at, owner, slug, title, khmer_term, category, description, flavor_profile, photo, photo_note, how_made, what_used_for, how_recipes_vary, source_credit, status, review_note from json_populate_recordset(null::public.entries, '[{"id":"7342bdab-16d9-4da4-8cab-014b32e99f51","created_at":"2026-11-06T02:10:38.63078+00:00","owner":"b816c751-8dd0-4030-af44-b4232622af05","slug":"traditional-khmer-fish-sauce","title":"Traditional Khmer Fish Sauce","khmer_term":"ទឹកត្រី","category":"Fermented Fish Paste and Preserve","description":"ទឹកត្រី គឺជាគ្រឿងផ្សំដ៏សំខាន់មួយក្នុងម្ហូបខ្មែរ ដែលផលិតពីត្រី និងអំបិលតាមរយៈដំណើរការបំប្លែងដោយមេជាតិធម្មជាតិ។ វាមានក្លិន និងរសជាតិពិសេស ហើយត្រូវបានប្រើប្រាស់ក្នុងការធ្វើម្ហូប និងទឹកជ្រលក់ជាច្រើនប្រភេទ។","flavor_profile":["Salty","umami","savoury","pungent","rich","fermented"],"photo":"https://zyagffedggxyyalatuwn.supabase.co/storage/v1/object/public/photos/b816c751-8dd0-4030-af44-b4232622af05/cc0096e5-e367-4aa4-9abf-0df82d33d12f.jpg","photo_note":"ទឹកត្រីដែលបានផលិតពីត្រីបំប្លែង និងរក្សាទុកក្នុងដប ឬពាងសម្រាប់ប្រើប្រាស់ក្នុងការចម្អិនម្ហូប។","how_made":"គេយកត្រីស្រស់មកសម្អាត រួចលាយជាមួយអំបិលក្នុងសមាមាត្រសមស្រប។ បន្ទាប់មក ដាក់ក្នុងធុងបិទជិត ឬពាងសម្រាប់ឱ្យវាធ្វើការបំប្លែងរយៈពេលយូរ។ នៅពេលដំណើរការបំប្លែងបានបញ្ចប់ គេច្រោះយកទឹកដែលមានរសជាតិប្រៃ និងក្លិនឈ្ងុយពិសេសមកប្រើប្រាស់។","what_used_for":"ទឹកត្រីត្រូវបានប្រើសម្រាប់បន្ថែមរសជាតិប្រៃ និងជម្រៅរសជាតិដល់ម្ហូបខ្មែរ។ គេប្រើវាក្នុងសម្ល ការឆា ទឹកជ្រលក់ និងទឹកត្រីកោះ។","how_recipes_vary":"វិធីផលិត និងរសជាតិអាចខុសគ្នាតាមតំបន់ ដោយអាស្រ័យលើប្រភេទត្រី បរិមាណអំបិល និងរយៈពេលនៃការបំប្លែង។ តំបន់ដែលមានសកម្មភាពនេសាទច្រើនតែងមានប្រពៃណីផលិតផលត្រីបំប្លែងផ្ទាល់ខ្លួន។","source_credit":"Grandmother","status":"published","review_note":null}, 
 {"id":"899f9476-40a0-4343-a607-984501f2f120","created_at":"2026-11-20T06:00:43.447776+00:00","owner":"1f4a2a8d-60bb-4dff-ac63-eff1b770a9df","slug":"salted-duck-eggs-303da2","title":"Salted Duck Eggs","khmer_term":"ពងទាប្រៃ","category":"Salt-Cured Eggs","description":"Fresh duck eggs left to cure in salt for weeks come out with a firm, salty white and a bright orange yolk that turns rich and almost buttery once cooked. They keep for months in a jar, and a little goes a long way beside plain rice or rice porridge.","flavor_profile":["salty","rich","savoury","creamy","umami"],"photo":"https://zyagffedggxyyalatuwn.supabase.co/storage/v1/object/public/photos/1f4a2a8d-60bb-4dff-ac63-eff1b770a9df/f758a7a3-794c-48ca-a5b2-d177fa88a54e.webp","photo_note":"Salted duck eggs cut in half, showing the firm white and the bright orange yolk.","how_made":"Fresh duck eggs are washed and checked for cracks, then cured in salt. One way is to sink them in a strong brine of salt and water, boiled and cooled first, and weigh them down so they stay under. The older way is to coat each egg in a thick paste of salt mixed with clay or rice husk ash, then pack them into a jar. Either way, the eggs rest somewhere cool and dark for about three to four weeks, and they are always boiled or steamed before eating.","what_used_for":"Salted duck eggs are eaten with plain rice or with rice porridge (bobor), where the salty yolk does the work of a sauce. They are also steamed with minced pork, chopped into stir-fries, and in Chinese-Khmer families the yolks go into mooncakes for the Mid-Autumn Festival.","how_recipes_vary":"Families differ in how much salt they use and how long they wait: a shorter cure gives a milder egg, a longer one a saltier, firmer yolk. Brine is the simpler method at home, while coating the eggs in salt and clay or ash is the older countryside way. Some families add a splash of rice wine to the brine.","source_credit":"grandmother","status":"published","review_note":null}, 
 {"id":"fa935f68-c8bb-41c8-9276-96fb50d8f9da","created_at":"2025-09-01T12:00:00+00:00","owner":"a4a773de-e49d-4e2e-9f0b-7b48685b67db","slug":"prahok","title":"Prahok","khmer_term":"ប្រហុក","category":"Fermented Fish Paste","description":"Salted, dried, and packed into clay jars to ferment for weeks — sometimes years — prahok turns freshwater catches from the Tonlé Sap (snakehead, featherback, riel) into an intensely pungent, salty paste. It''s the deep, funky note underneath samlor korko, amok, and prahok ktis — the flavor Khmer cooking is built on.","flavor_profile":["salty","pungent","savory","fermented"],"photo":"/images/prahok.jpg","photo_note":"A clay jar of dark, packed prahok paste with visible fish texture, next to a small dish of the paste served with fresh vegetables.","how_made":"Freshwater fish from the Tonlé Sap — snakehead, featherback, riel — are salted, dried, and packed into clay jars to ferment for weeks, sometimes years. The salt draws out moisture while natural enzymes break down the fish into a concentrated, intensely savory paste.","what_used_for":"Prahok is the deep, funky note underneath samlor korko, amok, and prahok ktis — the flavor Khmer cooking is built on. A pinch dissolves into soups, a spoonful thickens dips, and a smear on rice is a meal on its own.","how_recipes_vary":"Some families ferment longer for a more pungent paste; others blend different ratios of fish species. A jar from Battambang can taste noticeably different from one made in Phnom Penh — each carries the signature of the kitchen that made it.","source_credit":"grantourismotravels.com, figaroshakes.com, morethantemples.com","status":"published","review_note":null}, 
 {"id":"b4bc53ed-f91c-49fd-a794-f375c1b3c318","created_at":"2026-11-20T02:24:41.793017+00:00","owner":"b816c751-8dd0-4030-af44-b4232622af05","slug":"salted-duck-eggs","title":"Salted Duck Eggs","khmer_term":"ពងទាប្រៃ","category":"Salt-Cured Eggs","description":"Fresh duck eggs left to cure in salt for weeks come out with a firm, salty white and a bright orange yolk that turns rich and almost buttery once cooked. They keep for months in a jar, and a little goes a long way beside plain rice or rice porridge.","flavor_profile":["salty","rich","savoury","creamy","umami"],"photo":"https://zyagffedggxyyalatuwn.supabase.co/storage/v1/object/public/photos/b816c751-8dd0-4030-af44-b4232622af05/14d8de15-913c-4552-8358-7efb99fe55d7.webp","photo_note":"Salted duck eggs cut in half, showing the firm white and the bright orange yolk.","how_made":"Fresh duck eggs are washed and checked for cracks, then cured in salt. One way is to sink them in a strong brine of salt and water, boiled and cooled first, and weigh them down so they stay under. The older way is to coat each egg in a thick paste of salt mixed with clay or rice husk ash, then pack them into a jar. Either way, the eggs rest somewhere cool and dark for about three to four weeks, and they are always boiled or steamed before eating.","what_used_for":"Salted duck eggs are eaten with plain rice or with rice porridge (bobor), where the salty yolk does the work of a sauce. They are also steamed with minced pork, chopped into stir-fries, and in Chinese-Khmer families the yolks go into mooncakes for the Mid-Autumn Festival.","how_recipes_vary":"Families differ in how much salt they use and how long they wait: a shorter cure gives a milder egg, a longer one a saltier, firmer yolk. Brine is the simpler method at home, while coating the eggs in salt and clay or ash is the older countryside way. Some families add a splash of rice wine to the brine.","source_credit":"My grandmother","status":"returned","review_note":null}, 
 {"id":"c0c78858-284c-402c-a38e-03a958d991ed","created_at":"2025-09-01T11:59:00+00:00","owner":"a4a773de-e49d-4e2e-9f0b-7b48685b67db","slug":"kroeung","title":"Kroeung","khmer_term":"គ្រឿង","category":"Herb & Spice Paste","description":"Pounded by hand in a stone mortar until lemongrass, galangal, turmeric, garlic, shallots, and kaffir lime dissolve into one fragrant paste, kroeung is the citrusy, earthy backbone of Khmer cuisine. Individual and royal blends, in yellow or red, shift the character of dish after dish.","flavor_profile":["aromatic","citrusy","earthy","herbal"],"photo":"/images/kroeung.webp","photo_note":"A stone mortar and pestle filled with freshly pounded green-yellow kroeung paste, with whole lemongrass, turmeric root, and kaffir lime leaves beside it.","how_made":"Lemongrass, galangal, turmeric, garlic, shallots, and kaffir lime are pounded by hand in a stone mortar until they dissolve into one fragrant paste. The pounding releases essential oils that no blender can replicate.","what_used_for":"Kroeung is the citrusy, earthy backbone of Khmer cuisine — the foundation of soups, curries, and stir-fries. It''s the first thing that hits the pan and the last thing you taste.","how_recipes_vary":"Individual and royal blends come in yellow or red, shifting the character of dish after dish. Some families add more turmeric for colour, others more lemongrass for aroma. A royal kroeung might include kaffir lime peel and extra galangal.","source_credit":"en.wikipedia.org/wiki/Kroeung, chefnak.com","status":"published","review_note":null}, 
 {"id":"cbc5ead6-b5db-4f6d-a508-a402b0fa6fb3","created_at":"2025-09-01T11:58:00+00:00","owner":"a4a773de-e49d-4e2e-9f0b-7b48685b67db","slug":"tnot-skor","title":"Tnot Skor","khmer_term":"ស្ករត្នោត","category":"Palm Sugar","description":"Tapped from the sap of the Palmyra palm and slow-cooked down into granules, paste, block, or syrup, tnot skor (palm sugar) carries a deep, smoky caramel sweetness found nowhere else. Kampong Speu, its EU-recognized heartland, still divides the work by tradition: men climb the palms for sap, women cook it into sugar.","flavor_profile":["sweet","smoky","caramel","deep"],"photo":"/images/tnot-skor.jpg","photo_note":"Round blocks of golden-brown palm sugar stacked on a banana leaf, with a climber''s bamboo ladder against a palmyra palm trunk in the background.","how_made":"Sap is tapped from the inflorescence of the Palmyra palm and slow-cooked in wide woks until it reduces into granules, paste, blocks, or syrup. The longer it cooks, the darker and deeper the flavour becomes.","what_used_for":"Tnot skor carries a deep, smoky caramel sweetness used in desserts, sauces, marinades, and beverages — it''s the sweetener behind palm sugar lattes, caramel glazes, and traditional Khmer sweets.","how_recipes_vary":"Kampong Speu, its EU-recognized heartland, still divides the work by tradition: men climb the palms for sap, women cook it into sugar. Cooking time and temperature vary by family, changing the sugar''s colour from golden blonde to deep espresso brown.","source_credit":"fondazioneslowfood.com, tasteatlas.com, cambodianess.com","status":"published","review_note":null}, 
 {"id":"a08cbcd8-2296-494a-8cad-e71ab6d0b2a1","created_at":"2025-09-01T11:56:00+00:00","owner":"a4a773de-e49d-4e2e-9f0b-7b48685b67db","slug":"phaok","title":"Phaok","khmer_term":"ផ្អក","category":"Fermented Fish or Meat Paste","description":"Chopped fish or meat mixed with salt, sugar, yeast, and rice, then sealed airtight to ferment, phaok turns sour and savory over days — the base for ផ្អកចំហុយ (steamed phaok) and ផ្អកចិញ្ច្រាំ (fermented vegetable paste).","flavor_profile":["sour","savory","salty","fermented"],"photo":"/images/phaok.jpg","photo_note":"A glass jar of chopped, fermented phaok with visible rice grains, next to a steamed phaok dish served in a banana-leaf bowl.","how_made":"Chopped fish or meat is mixed with salt, sugar, yeast, and rice, then sealed airtight to ferment. The rice feeds the fermentation while the yeast and salt control spoilage, producing a sour-savory paste over days.","what_used_for":"Phaok is the base for ផ្អកចំហុយ (steamed phaok) and ផ្អកចិញ្ច្រាំ (fermented vegetable paste). It can be steamed as a side dish, stirred into soups, or used as a flavouring for stir-fried vegetables.","how_recipes_vary":"Recipes vary by family: some use fish, others use pork or chicken. The fermentation time adjusts the sourness, and the choice of rice — sticky or regular — changes the texture from coarse to silky.","source_credit":"My grandmother","status":"published","review_note":null}, 
 {"id":"8c001ae7-8a3e-4fe2-9219-d4ad5f691fb4","created_at":"2025-09-01T11:57:00+00:00","owner":"a4a773de-e49d-4e2e-9f0b-7b48685b67db","slug":"trey-ngeat","title":"Trey Ngeat","khmer_term":"ត្រីងៀត","category":"Dried & Cured Fish","description":"Trey ngeat is a traditional Cambodian dried fish — most commonly made from snakehead fish (trey ros), though any freshwater fish can be used. It''s cured with salt and sometimes sugar, chili, or a chicken soup base, then sun-dried until it develops a sweet-and-salty, smoky flavour.","flavor_profile":["sweet","salty","smoky","chewy"],"photo":"/images/trey-ngeat.webp","photo_note":"A woven tray of sun-dried trey ngeat — whole fish splayed open, glistening with salt crystals under the afternoon sun.","how_made":"Fresh fish — most commonly snakehead (trey ros) — are cleaned, split open, and rubbed with salt. Some families add sugar, chili, or a chicken soup base to the cure. The fish are then laid out under the sun for one to three days, depending on the weather, until they turn golden-brown and develop a smoky-sweet aroma.","what_used_for":"Trey ngeat is typically fried until crispy and served as a side dish with rice, fresh vegetables, and dipping sauce. It''s also crumbled over salads, stir-fried into noodles, or eaten as a snack — the salty-sweet crunch carries any dish it touches.","how_recipes_vary":"The cure varies widely: some families keep it simple with just salt; others add garlic, palm sugar, or a commercial chicken soup powder for extra depth. The fish species changes too — snakehead is traditional, but catfish, mackerel, or even small river fish are used depending on what''s caught that season.","source_credit":"My grandmother","status":"published","review_note":null}, 
 {"id":"a0840e79-9209-4cf1-b234-d78413b5564c","created_at":"2025-09-01T11:55:00+00:00","owner":"a4a773de-e49d-4e2e-9f0b-7b48685b67db","slug":"sach-ko-ngeat","title":"Sach Ko Ngeat","khmer_term":"សាច់គោងៀត","category":"Dried & Cured Beef","description":"Lean beef is cut into long strips, rubbed with salt, sugar, garlic, and often a splash of fish sauce, then sun-dried until it turns dark, firm, and glossy. Chewy and savory-sweet, sach ko ngeat keeps for weeks without refrigeration — a snack, a side, and a way of carrying meat through the season.","flavor_profile":["savory","sweet","salty","chewy"],"photo":"/images/sach-ko-ngeat.jpg","photo_note":"Long strips of dark, sun-dried sach ko ngeat stacked on a woven bamboo tray, their surface glossy with cure.","how_made":"Lean beef — usually top round or sirloin — is trimmed of sinew, then cut into long strips along the grain. The strips are rubbed with salt, palm sugar, garlic, and often black pepper, and left to cure for a few hours or overnight so the seasoning draws into the meat. They are then laid on bamboo trays or hung on racks and sun-dried for one to three days, turned and pressed so they dry evenly and no moisture stays trapped inside. Once the strips are dark, firm, and glossy, they are rested for a day, then stored in a covered jar or in the refrigerator. Before eating they are grilled or fried until the edges crisp and the outside caramelises.","what_used_for":"Sach ko ngeat is most often grilled or fried and eaten with rice as a side dish, or torn into strips as a snack with beer. It is crumbled over rice porridge (borbor) and over plain rice, used as a filling for sandwiches and baguette-style rolls, and pounded with chili and lime into a chewy, savory relish. Because it needs no refrigeration, it is also classic travel food — wrapped in paper or banana leaf for long journeys.","how_recipes_vary":"Every household cures it a little differently: some keep it to salt and sugar, others add garlic, galangal, black pepper, or a spoonful of honey, so the sweet-to-savory balance shifts from kitchen to kitchen. The cut matters too — thin strips dry fast and turn brittle, while thick pieces stay dense and chewy. Drying time depends on the weather and on how firm the cook wants the finished meat, and many families now dry it partway in the sun and finish it in the refrigerator. Texture is a point of pride: some like it leathery enough to chew for a while, others soft enough to tear by hand.","source_credit":"My grandmother","status":"published","review_note":null}, 
 {"id":"d77e7de7-db05-4bc6-9c12-89ed4ac322ac","created_at":"2025-09-01T11:54:00+00:00","owner":"a4a773de-e49d-4e2e-9f0b-7b48685b67db","slug":"chaipov","title":"Chaipov","khmer_term":"ឆៃប៉ូវ","category":"Preserved Radish","description":"White radish is salted, pressed, and dried, then cured in a sweet-savory syrup until the strips turn amber and chewy. Crunchy, concentrated, and salty-sweet, chaipov is a small handful of flavor that Khmer kitchens keep on hand for omelettes, stir-fries, and rice porridge.","flavor_profile":["sweet","salty","crunchy","concentrated"],"photo":"/images/chaipov.jpg","photo_note":"Folded strips of golden-brown preserved radish piled on a small scalloped plate.","how_made":"Fresh white radish is washed, trimmed, and cut into thick strips, then heavily salted and left to draw out its water for a day or more. The salted radish is weighted down and pressed to squeeze out the remaining liquid, then spread out to dry in the sun until it is limp but still pliable. Many families then cure the dried strips in a sweet-savory brine of sugar, salt, and sometimes soy or fish sauce, letting them soak for several days until they take on an amber colour and a chewy bite. Packed tightly into jars, chaipov keeps for months; before use it is rinsed, sometimes soaked to soften, and chopped. Salt does the preserving first, and the sweet cure comes after to concentrate and round off the edge.","what_used_for":"Chopped fine, chaipov is stirred into egg omelettes and steamed egg dishes for a salty-sweet bite. It is fried with garlic as a side dish, added to stir-fried vegetables, pork, and noodles, and spooned over rice porridge (borbor) or plain rice. It also goes into savory-sweet braises and is set out as a condiment beside grilled meats.","how_recipes_vary":"The balance of sugar to salt is the biggest variable — some families make a distinctly sweet, syrupy chaipov, others a saltier, drier one. The cut differs as well: fine shreds dry quickly and stay crisp, while thick strips stay meatier and chewier. Drying time is set by the weather and by how firm the cook wants the final texture, and some households skip the sweet cure entirely and simply salt and sun-dry the radish. Market stall to market stall, the same range shows up, so no two jars taste quite alike.","source_credit":"My grandmother","status":"published","review_note":null}, 
 {"id":"f3e6cddf-dcd3-4697-a940-5f4e03022b48","created_at":"2025-09-01T11:53:00+00:00","owner":"a4a773de-e49d-4e2e-9f0b-7b48685b67db","slug":"spey-jruk","title":"Spey Jruk","khmer_term":"ស្ពៃជ្រក់","category":"Fermented Mustard Greens","description":"Mustard greens are salted, packed tight, and left to ferment until they turn sour, crisp, and olive-green. Spey jruk is the Khmer pickle — a tangy, salty foil for rich grilled meats and heavy soups, made in jars that sit in the corner of the kitchen for weeks.","flavor_profile":["sour","salty","crisp","fermented"],"photo":"/images/spey-jruk.jpg","photo_note":"A wooden bowl of chopped, fermented mustard greens with fresh red chilies and lime wedges beside it.","how_made":"Mustard greens are washed, then withered in the sun or air-dried for a few hours until the leaves soften and lose some of their moisture. They are layered with salt — and often a little sugar and a spoonful of cooked rice or rice water to feed the fermentation — then packed tightly into a jar or clay crock and weighted so the greens stay under their own brine. The jar is left at room temperature for several days to a few weeks, until the greens turn sour, olive-green, and pleasantly crisp. Kept cool, spey jruk lasts for months; before eating it is rinsed, squeezed, and chopped to taste.","what_used_for":"Spey jruk is served as a sour side dish next to grilled meats, fish, and rich stews, cutting through the fat. It is stir-fried with pork, beef, or eggs, dropped into soups for a tangy lift, and eaten straight with rice and a dip of prahok or chili. Chopped, it goes into omelettes and fried rice, and it is a common accompaniment to rice porridge (borbor).","how_recipes_vary":"Fermentation time is the main variable — a few days gives a mild, crunchy pickle, while several weeks makes it deeply sour and soft. Some families steer the sourness with garlic, chili, palm sugar, or a splash of rice water; others salt the greens heavily and leave the sugar out. The greens themselves change with the season and with the market, and some cooks press the pickle hard while others leave it loose in the jar. Each batch carries the taste of the kitchen that started it.","source_credit":"My grandmother","status":"published","review_note":null}, 
 {"id":"f49631a1-d4fc-46a1-8bb1-b253a52a1d34","created_at":"2025-09-01T11:52:00+00:00","owner":"a4a773de-e49d-4e2e-9f0b-7b48685b67db","slug":"trey-chaar","title":"Trey Chaar","khmer_term":"ត្រីឆ្អើរ","category":"Smoked Fish","description":"Freshwater fish are salted, then hung over a slow, smoky fire until the flesh firms and the skin turns amber. Trey chaar is Cambodia''s smoked fish — deeply savory, lightly salty, and smoky enough to season a whole pot of rice.","flavor_profile":["smoky","savory","salty","firm"],"photo":"/images/trey-chaar.jpg","photo_note":"Rows of golden-brown smoked fish laid out on bamboo mats beside a bundle of smoked fish hung to dry.","how_made":"Freshwater fish — snakehead, catfish, and other river fish — are cleaned and gutted, sometimes split open and sometimes left whole, then rubbed inside and out with salt and left to sit for an hour or overnight. They are hung from bamboo rails or laid on a rack over a slow, smoldering fire of wood, coconut husk, or rice husk, kept low and smoky so the fish cures and dries rather than grills. After a few hours to a day the flesh firms up and the skin darkens to amber-brown. The fish is then rested, cooled, and stored hanging in a dry, airy place or in a jar, where the salt and smoke keep it for weeks.","what_used_for":"Trey chaar is usually grilled or fried to re-crisp the skin, then eaten with rice as a main or a side dish with fresh vegetables and a chili or prahok dip. It is flaked into fried rice, added to soups and curries for smoky depth, and crumbled into salads. Small smoked fish are pounded with chili, garlic, and lime into a smoky relish, and the fish is also eaten on its own as a snack.","how_recipes_vary":"Families differ on how much salt goes into the rub and how long the fish rests before it meets the fire. The smoke itself changes with the fuel — coconut husk gives a sweet, dark smoke, rice husk a gentler one, and hardwood something sharper — so no two batches taste the same. Some cooks smoke lightly for a moist, tender fish, others hard and long for a dry one that keeps. The species is whatever the catch provides, and the size of the fish sets the timing.","source_credit":"My grandmother","status":"published","review_note":null}, 
 {"id":"65645326-478e-4fff-bc1d-77a761a1907c","created_at":"2025-09-01T11:51:00+00:00","owner":"a4a773de-e49d-4e2e-9f0b-7b48685b67db","slug":"kwa-ko","title":"Kwa Ko","khmer_term":"ខ្វាគោ","category":"Fermented Beef Sausage","description":"Beef is minced with garlic, salt, sugar, and rice, packed into casings, then fermented and dried until the links firm up and turn deep red. Sour, savory, and faintly smoky, kwa ko turns one animal into provisions that hold for weeks.","flavor_profile":["savory","slightly sour","aromatic","smoky"],"photo":"/images/kwa-ko.jpg","photo_note":"Links of dark red, cured kwa ko sausage coiled in a woven bamboo basket.","how_made":"Beef is minced or pounded, then mixed with salt, sugar, garlic, and often cooked rice or a little rice powder, which feeds the fermentation and helps the sausage set. Some families season the mixture further with black pepper, chili, or galangal. The mixture is packed into natural casings and tied into short links, then left to ferment at room temperature for a day or two. The links are afterwards hung or laid out to dry and firm up — sometimes in the sun, sometimes over a light smoke — until they turn deep red and dense. Stored cool or in a jar they keep for weeks, and before eating they are grilled, fried, or steamed and sliced.","what_used_for":"Kwa ko is grilled or pan-fried and sliced into rounds, eaten with rice as a main or a side dish. It is a popular snack with beer and a common picnic and travel food, because it keeps without refrigeration. Sliced, it goes into fried rice, stir-fries, and noodle dishes, and it is usually set out with fresh vegetables, herbs, and a chili-lime or prahok dip.","how_recipes_vary":"Seasoning is where households diverge: some keep kwa ko simply salty and garlicky, others push the sugar for a sweeter, stickier link or add pepper, chili, and galangal for heat and aroma. How long the mixture ferments before drying decides the sourness, and how finely the beef is minced and how long it dries decides the texture — soft and juicy links or hard and chewy ones. Some cooks smoke the links lightly, others dry them in the sun, and the fat-to-lean ratio of the beef moves the finished sausage from dry and firm to rich and tender.","source_credit":"My grandmother","status":"published","review_note":null}]');

insert into public.admins (user_id) overriding system value select user_id from json_populate_recordset(null::public.admins, '[{"user_id":"a4a773de-e49d-4e2e-9f0b-7b48685b67db"}]');

insert into public.reviewers (user_id) overriding system value select user_id from json_populate_recordset(null::public.reviewers, '[{"user_id":"a4a773de-e49d-4e2e-9f0b-7b48685b67db"}]');

alter table public.entries add constraint entries_slug_check CHECK ((slug ~ '^[a-z0-9-]+$'::text)) NOT VALID;
alter table public.entries add constraint entries_title_length CHECK (((char_length(TRIM(BOTH FROM title)) >= 1) AND (char_length(TRIM(BOTH FROM title)) <= 100))) NOT VALID;
alter table public.entries add constraint entries_khmer_term_khmer CHECK ((((char_length(TRIM(BOTH FROM khmer_term)) >= 1) AND (char_length(TRIM(BOTH FROM khmer_term)) <= 100)) AND (khmer_term ~ '[ក-៿]'::text))) NOT VALID;
alter table public.entries add constraint entries_category_length CHECK (((char_length(TRIM(BOTH FROM category)) >= 1) AND (char_length(TRIM(BOTH FROM category)) <= 50))) NOT VALID;
alter table public.entries add constraint entries_slug_length CHECK ((char_length(slug) <= 80)) NOT VALID;
alter table public.entries add constraint entries_description_length CHECK (((char_length(TRIM(BOTH FROM description)) >= 20) AND (char_length(TRIM(BOTH FROM description)) <= 3000))) NOT VALID;
alter table public.entries add constraint entries_how_made_length CHECK (((how_made IS NULL) OR ((char_length(TRIM(BOTH FROM how_made)) >= 20) AND (char_length(TRIM(BOTH FROM how_made)) <= 3000)))) NOT VALID;
alter table public.entries add constraint entries_what_used_for_length CHECK (((what_used_for IS NULL) OR ((char_length(TRIM(BOTH FROM what_used_for)) >= 20) AND (char_length(TRIM(BOTH FROM what_used_for)) <= 3000)))) NOT VALID;
alter table public.entries add constraint entries_how_recipes_vary_length CHECK (((how_recipes_vary IS NULL) OR ((char_length(TRIM(BOTH FROM how_recipes_vary)) >= 20) AND (char_length(TRIM(BOTH FROM how_recipes_vary)) <= 3000)))) NOT VALID;
alter table public.entries add constraint entries_flavor_profile_shape CHECK (((cardinality(flavor_profile) <= 8) AND entry_tags_ok(flavor_profile))) NOT VALID;
alter table public.entries add constraint entries_photo_note_length CHECK (((photo IS NULL) OR ((photo_note IS NOT NULL) AND ((char_length(TRIM(BOTH FROM photo_note)) >= 10) AND (char_length(TRIM(BOTH FROM photo_note)) <= 300))))) NOT VALID;
alter table public.entries add constraint entries_source_credit_length CHECK (((source_credit IS NULL) OR ((char_length(TRIM(BOTH FROM source_credit)) >= 3) AND (char_length(TRIM(BOTH FROM source_credit)) <= 200)))) NOT VALID;
alter table public.entries add constraint entries_photo_present CHECK ((char_length(TRIM(BOTH FROM photo)) > 0)) NOT VALID;
alter table public.entries add constraint entries_status_values CHECK ((status = ANY (ARRAY['pending'::text, 'published'::text, 'returned'::text]))) NOT VALID;
alter table public.entries add constraint entries_photo_source CHECK (((photo ~ '^/images/[a-z0-9-]+\.(jpg|jpeg|png|webp)$'::text) OR (photo ~ '^https://zyagffedggxyyalatuwn\.supabase\.co/storage/v1/object/public/photos/[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpg|png|webp)$'::text))) NOT VALID;
alter table public.entries add constraint entries_owner_fkey FOREIGN KEY (owner) REFERENCES auth.users(id) NOT VALID;
alter table public.admins add constraint admins_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE NOT VALID;
alter table public.reviewers add constraint reviewers_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE NOT VALID;

alter table public.entries enable row level security;
alter table public.admins enable row level security;
alter table public.reviewers enable row level security;

drop policy if exists "users see their own admin row" on public.admins;
create policy "users see their own admin row" on public.admins as PERMISSIVE for SELECT to authenticated
  using ((user_id = ( SELECT auth.uid() AS uid)));

drop policy if exists "admins delete any entry" on public.entries;
create policy "admins delete any entry" on public.entries as PERMISSIVE for DELETE to authenticated
  using (is_admin());

drop policy if exists "admins edit any entry" on public.entries;
create policy "admins edit any entry" on public.entries as PERMISSIVE for UPDATE to authenticated
  using (is_admin())
  with check ((( SELECT is_admin() AS is_admin) AND ((status = 'pending'::text) OR ( SELECT is_reviewer() AS is_reviewer))));

drop policy if exists "anyone can read published entries" on public.entries;
create policy "anyone can read published entries" on public.entries as PERMISSIVE for SELECT to public
  using (((status = 'published'::text) OR (( SELECT auth.uid() AS uid) = owner) OR ( SELECT is_reviewer() AS is_reviewer)));

drop policy if exists "owners add their own entries" on public.entries;
create policy "owners add their own entries" on public.entries as PERMISSIVE for INSERT to authenticated
  with check (((( SELECT auth.uid() AS uid) = owner) AND (status = 'pending'::text)));

drop policy if exists "owners delete their own entries" on public.entries;
create policy "owners delete their own entries" on public.entries as PERMISSIVE for DELETE to authenticated
  using ((auth.uid() = owner));

drop policy if exists "owners edit their own entries" on public.entries;
create policy "owners edit their own entries" on public.entries as PERMISSIVE for UPDATE to authenticated
  using ((( SELECT auth.uid() AS uid) = owner))
  with check (((( SELECT auth.uid() AS uid) = owner) AND ((status = 'pending'::text) OR ( SELECT is_reviewer() AS is_reviewer))));

drop policy if exists "admins delete any photo" on storage.objects;
create policy "admins delete any photo" on storage.objects as PERMISSIVE for DELETE to authenticated
  using (((bucket_id = 'photos'::text) AND is_admin() AND (NOT photo_in_use(name))));

drop policy if exists "admins see any photo" on storage.objects;
create policy "admins see any photo" on storage.objects as PERMISSIVE for SELECT to authenticated
  using (((bucket_id = 'photos'::text) AND is_admin()));

drop policy if exists "contributors delete their own photos" on storage.objects;
create policy "contributors delete their own photos" on storage.objects as PERMISSIVE for DELETE to authenticated
  using (((bucket_id = 'photos'::text) AND ((storage.foldername(name))[1] = ( SELECT (auth.uid())::text AS uid)) AND (NOT photo_in_use(name))));

drop policy if exists "contributors see their own photos" on storage.objects;
create policy "contributors see their own photos" on storage.objects as PERMISSIVE for SELECT to authenticated
  using (((bucket_id = 'photos'::text) AND ((storage.foldername(name))[1] = ( SELECT (auth.uid())::text AS uid))));

drop policy if exists "contributors upload into their own folder" on storage.objects;
create policy "contributors upload into their own folder" on storage.objects as PERMISSIVE for INSERT to authenticated
  with check (((bucket_id = 'photos'::text) AND ((storage.foldername(name))[1] = ( SELECT (auth.uid())::text AS uid))));

CREATE TRIGGER entries_lock_created_at BEFORE INSERT OR UPDATE ON public.entries FOR EACH ROW EXECUTE FUNCTION entries_lock_created_at();
CREATE TRIGGER entries_lock_slug BEFORE UPDATE ON public.entries FOR EACH ROW EXECUTE FUNCTION entries_lock_slug();
CREATE TRIGGER entries_lock_owner BEFORE UPDATE ON public.entries FOR EACH ROW EXECUTE FUNCTION entries_lock_owner();
CREATE TRIGGER entries_photo_own_folder BEFORE INSERT OR UPDATE ON public.entries FOR EACH ROW EXECUTE FUNCTION entries_photo_own_folder();
CREATE TRIGGER entries_lock_id BEFORE UPDATE ON public.entries FOR EACH ROW EXECUTE FUNCTION entries_lock_id();

revoke all on table public.entries from anon, authenticated;
grant maintain, select on table public.entries to anon;
grant delete, insert, maintain, select, update on table public.entries to authenticated;
revoke all on table public.admins from anon, authenticated;
grant maintain, select on table public.admins to authenticated;
revoke all on table public.reviewers from anon, authenticated;

revoke all on function entry_tags_ok(text[]) from public, anon, authenticated;
grant execute on function entry_tags_ok(text[]) to public;
grant execute on function entry_tags_ok(text[]) to anon;
grant execute on function entry_tags_ok(text[]) to authenticated;
revoke all on function entries_lock_created_at() from public, anon, authenticated;
grant execute on function entries_lock_created_at() to public;
grant execute on function entries_lock_created_at() to anon;
grant execute on function entries_lock_created_at() to authenticated;
revoke all on function entries_lock_slug() from public, anon, authenticated;
grant execute on function entries_lock_slug() to public;
grant execute on function entries_lock_slug() to anon;
grant execute on function entries_lock_slug() to authenticated;
revoke all on function is_admin() from public, anon, authenticated;
grant execute on function is_admin() to authenticated;
revoke all on function is_reviewer() from public, anon, authenticated;
grant execute on function is_reviewer() to public;
grant execute on function is_reviewer() to anon;
grant execute on function is_reviewer() to authenticated;
revoke all on function entries_lock_owner() from public, anon, authenticated;
grant execute on function entries_lock_owner() to public;
grant execute on function entries_lock_owner() to anon;
grant execute on function entries_lock_owner() to authenticated;
revoke all on function photo_in_use(text) from public, anon, authenticated;
grant execute on function photo_in_use(text) to authenticated;
revoke all on function entries_photo_own_folder() from public, anon, authenticated;
grant execute on function entries_photo_own_folder() to public;
grant execute on function entries_photo_own_folder() to anon;
grant execute on function entries_photo_own_folder() to authenticated;
revoke all on function entries_lock_id() from public, anon, authenticated;
grant execute on function entries_lock_id() to public;
grant execute on function entries_lock_id() to anon;
grant execute on function entries_lock_id() to authenticated;
revoke all on function review_entry(uuid,text,text) from public, anon, authenticated;
grant execute on function review_entry(uuid,text,text) to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values ('photos', 'photos', 't', '5242880', '{image/jpeg,image/png,image/webp}') on conflict (id) do nothing;

commit;
