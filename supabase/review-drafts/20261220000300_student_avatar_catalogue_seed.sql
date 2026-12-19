-- TEST FEATURE — Student Avatar Catalogue Seed
-- REVIEW DRAFT ONLY. DO NOT EXECUTE UNTIL THE AVATAR TABLE MIGRATION SUCCEEDS AND THE USER EXPLICITLY APPROVES THE SEED.
--
-- Intended for the separately approved avatar_library migration.
-- Inserts the 12 locally installed WebP artwork entries.
-- Blue Hoodie is the initial default avatar.
-- Refuses to seed if the catalogue already contains records.

BEGIN;

DO $seed$
BEGIN
    IF EXISTS (SELECT 1 FROM public.avatar_library) THEN
        RAISE EXCEPTION
            'Avatar catalogue is not empty; review existing records before seeding.';
    END IF;

    INSERT INTO public.avatar_library (
        slug,
        display_name,
        asset_path,
        active,
        is_default,
        display_order
    )
    VALUES
        ('blue-hoodie-boy', 'Blue Hoodie', 'assets/student-avatars/blue-hoodie-boy.webp', true, true, 1),
        ('blue-striped-shirt-boy', 'Blue Striped Shirt', 'assets/student-avatars/blue-striped-shirt-boy.webp', true, false, 2),
        ('colorful-beads-girl', 'Colorful Beads', 'assets/student-avatars/colorful-beads-girl.webp', true, false, 3),
        ('denim-jacket-girl', 'Denim Jacket', 'assets/student-avatars/denim-jacket-girl.webp', true, false, 4),
        ('green-glasses-boy', 'Green Glasses', 'assets/student-avatars/green-glasses-boy.webp', true, false, 5),
        ('pink-braids-girl', 'Pink Braids', 'assets/student-avatars/pink-braids-girl.webp', true, false, 6),
        ('purple-glasses-braids-girl', 'Purple Glasses and Braids', 'assets/student-avatars/purple-glasses-braids-girl.webp', true, false, 7),
        ('purple-heart-curly-girl', 'Purple Heart Curls', 'assets/student-avatars/purple-heart-curly-girl.webp', true, false, 8),
        ('red-cap-boy', 'Red Cap', 'assets/student-avatars/red-cap-boy.webp', true, false, 9),
        ('school-uniform-boy', 'School Uniform', 'assets/student-avatars/school-uniform-boy.webp', true, false, 10),
        ('winking-green-shirt-boy', 'Winking Green Shirt', 'assets/student-avatars/winking-green-shirt-boy.webp', true, false, 11),
        ('yellow-star-buns-girl', 'Yellow Star Buns', 'assets/student-avatars/yellow-star-buns-girl.webp', true, false, 12);
END;
$seed$;

COMMIT;
