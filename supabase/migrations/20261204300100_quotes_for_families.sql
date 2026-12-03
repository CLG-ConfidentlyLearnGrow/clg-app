-- Summary: swaps the quote list for quotes that speak to families and
-- students (Carla, 4 Dec 2026).
--
-- Carla: "The quotes are fantastic, but they need to be more people focused
-- and more focused on what a family and student are needing to hear." She
-- approved the 20 quotes below (confidence, progress one step at a time,
-- being supported, and love of learning) on 4 Dec 2026.
--
-- What this does (module: quotes, its own tables only):
--   * Removes the 17 starting quotes that are being replaced (matched by
--     their exact words, so any quote Carla added herself is kept).
--   * Adds the new quotes, and puts all 20 in the approved order.
--   * Three starting quotes stay (Confucius, Carol Dweck, Maya Angelou);
--     they just move to their new place in the order.
-- If a removed quote had been chosen as a quote of the month, that choice
-- is cleared too, and the month goes back to taking its turn from the list.
--
-- Safe to run more than once. Run after 20261124711800_quotes.sql.

-- ---------------------------------------------------------------------------
-- 1. Take out the 17 quotes being replaced
-- ---------------------------------------------------------------------------
delete from public.quotes -- removes rows from the quote list
where lower(btrim(body)) in ( -- whose words match one of these (ignoring capitals and spaces at the ends):
  lower('The impediment to action advances action. What stands in the way becomes the way.'), -- old quote 1 (Marcus Aurelius)
  lower('Waste no more time arguing about what a good man should be. Be one.'), -- old quote 2 (Marcus Aurelius)
  lower('We suffer more often in imagination than in reality.'), -- old quote 3 (Seneca)
  lower('Luck is what happens when preparation meets opportunity.'), -- old quote 4 (attributed to Seneca)
  lower('It is not what happens to you, but how you react to it that matters.'), -- old quote 5 (attributed to Epictetus)
  lower('We are what we repeatedly do. Excellence, then, is not an act, but a habit.'), -- old quote 6 (Will Durant)
  lower('You do not rise to the level of your goals. You fall to the level of your systems.'), -- old quote 7 (James Clear)
  lower('The obstacle is the way.'), -- old quote 8 (Ryan Holiday)
  lower('Discipline equals freedom.'), -- old quote 9 (Jocko Willink)
  lower('Volume negates luck.'), -- old quote 10 (Alex Hormozi)
  lower('Desire is a contract that you make with yourself to be unhappy until you get what you want.'), -- old quote 11 (Naval Ravikant)
  lower('Saving money is the gap between your ego and your income.'), -- old quote 12 (Morgan Housel)
  lower('Clarity about what matters provides clarity about what does not.'), -- old quote 13 (Cal Newport)
  lower('Discipline is the bridge between goals and accomplishment.'), -- old quote 16 (Jim Rohn)
  lower('It takes 20 years to build a reputation and five minutes to ruin it.'), -- old quote 17 (Warren Buffett)
  lower('The main thing is to keep the main thing the main thing.'), -- old quote 18 (Stephen Covey)
  lower('Do what you can, with what you have, where you are.') -- old quote 19 (attributed to Theodore Roosevelt)
); -- end of the list (a month that had one of these chosen is cleared by the table's own link)

-- ---------------------------------------------------------------------------
-- 2. Add the approved 20, in Carla's order
-- ---------------------------------------------------------------------------
insert into public.quotes (body, who, theme, position) values -- the rows (position sets the order the days go through):
  ('Believe you can and you are halfway there.', 'Attributed to Theodore Roosevelt', 'Confidence', 10), -- quote 1
  ('Courage does not always roar. Sometimes courage is the quiet voice at the end of the day saying, "I will try again tomorrow."', 'Mary Anne Radmacher', 'Confidence', 20), -- quote 2
  ('The expert in anything was once a beginner.', 'Attributed to Helen Hayes', 'Confidence', 30), -- quote 3
  ('It always seems impossible until it is done.', 'Attributed to Nelson Mandela', 'Confidence', 40), -- quote 4
  ('A person who never made a mistake never tried anything new.', 'Attributed to Albert Einstein', 'Confidence', 50), -- quote 5
  ('It does not matter how slowly you go as long as you do not stop.', 'Attributed to Confucius', 'Progress', 60), -- quote 6 (kept from the starting list)
  ('Success is the sum of small efforts, repeated day in and day out.', 'Robert Collier', 'Progress', 70), -- quote 7
  ('Becoming is better than being.', 'Carol Dweck, Mindset', 'Progress', 80), -- quote 8 (kept from the starting list)
  ('Start where you are. Use what you have. Do what you can.', 'Arthur Ashe', 'Progress', 90), -- quote 9
  ('I am always doing that which I cannot do, in order that I may learn how to do it.', 'Pablo Picasso', 'Progress', 100), -- quote 10
  ('Asking for help is not a sign of weakness. It is a sign of strength.', 'Barack Obama, speech to students, 2009', 'Support', 110), -- quote 11
  ('Every child deserves a champion: an adult who will never give up on them, who understands the power of connection and insists that they become the best that they can possibly be.', 'Rita Pierson', 'Support', 120), -- quote 12
  ('Alone we can do so little; together we can do so much.', 'Helen Keller', 'Support', 130), -- quote 13
  ('Tell me and I forget, teach me and I may remember, involve me and I learn.', 'Often attributed to Benjamin Franklin', 'Support', 140), -- quote 14
  ('The beautiful thing about learning is that nobody can take it away from you.', 'B.B. King', 'Learning', 150), -- quote 15
  ('The more that you read, the more things you will know. The more that you learn, the more places you will go.', 'Dr. Seuss', 'Learning', 160), -- quote 16
  ('What we learn with pleasure we never forget.', 'Alfred Mercier', 'Learning', 170), -- quote 17
  ('Do the best you can until you know better. Then when you know better, do better.', 'Maya Angelou', 'Learning', 180), -- quote 18 (kept from the starting list)
  ('Education is not the filling of a pail, but the lighting of a fire.', 'Attributed to W. B. Yeats', 'Learning', 190), -- quote 19
  ('You are braver than you believe, stronger than you seem, and smarter than you think.', 'Christopher Robin, Pooh''s Grand Adventure', 'Confidence', 200) -- quote 20
on conflict (lower(btrim(body))) do update -- a quote already there (the three kept ones, or a second run of this file):
  set who = excluded.who, theme = excluded.theme, position = excluded.position, active = true, updated_at = now(); -- moves it to its new place and makes sure it is in use
