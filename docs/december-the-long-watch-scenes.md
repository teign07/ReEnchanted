# The Long Watch — scene drafts

Draft 2, 2026-11-25. Story bible: [december-the-long-watch.md](december-the-long-watch.md).
Nothing here is in a pack. It's marked up for the pack conversion the way November's drafts were:
**ids**, **nodes**, **prompts**, **choices** with their **results**, a **braid** line per
choice, the main **Cast memories** and **gossip**, **recalls** with their fallbacks, and now
**insertions**: the Reader's own crossing sentence quoted into a later node, with the fallback a
Reader gets when they didn't answer. The Book narrates; it has no hands; the Reader carries it.

Every scene, crossing, night and interlude is written in full.

**Insertion markup.** `{insert:<crossing>}` marks where the Reader's sentence goes. *With* is the
quotation template (`{sentence}` is the Reader's words). *Without* is the fallback, and it's never
a reproach. One insertion per node, so scenes that quote twice are cut into two nodes.

---

## 1. The Roll of the House

**id** `december.scene.the-roll` · **When** Thu Dec 3, evening · **Room** the Great Hall · **Cast**
Lydia Boggle, Penny Blackletter, Ambrose Trencher, Professor Momort, the Book
**Recalls** November's name choice (`november:name-given` / `-borrowed` / `-kept`)

**Opening (desk line):** Professor Boggle's reading out everybody's name. Yours is on the list.

### Node `entry`

There's a lectern in the Great Hall that nobody uses. It's oak, gone black, and it's carved like
an owl holding a book in its feet. Tonight there's a book on it.

It's long and narrow and bound in cracked green leather, and it's older than me. I can smell it
from the door. Lamp oil and mouse and a great many hands.

Professor Boggle stands behind it with her glint-lens on its ribbon and her keys at her belt. She
keeps the rooms. She knows which stairs creak and which chimneys need a word and where every key
in the Academy is, including three that don't fit anything any more. She doesn't usually stand at
lecterns. She looks like she'd rather be mending something.

"The Headmistress has asked for the Roll of the House," she says. "So we're taking it."

The Hall goes quiet. Even the banners stop moving.

"It's an old custom," Boggle says. "Older than the Academy. Before midwinter you read out every
soul under the roof, and every soul answers. Then the house knows who's in it."

Penny's at the front with a catalog card in each hand and a pencil behind each ear. She takes
one down. "Why before midwinter?"

Boggle turns a page. It sounds like a dry leaf.

"Because of what goes over," she says. "On the long nights."

Nobody asks what goes over. I think everybody's decided not to.

She starts reading.

She reads the students first, oldest to newest. Every name, and every name gets a "Here." Some
loud, some mumbled into scarves. Then the faculty. Then Ambrose, and he says "Here" from the back,
with a tea towel over his shoulder, like he's been called away from something that might burn.

Then she gets to the bit I didn't expect.

"The long table in the Kitchens," she reads.

And Ambrose says, "Here," for it.

"The owl lectern. The third stair on the north staircase, the one that complains. The clock in
the Stacks that's eleven minutes slow and won't be told."

Somebody answers for every one. Penny for the clock. A first-year for the stair, giggling, and
then not giggling, because Boggle's looking at her over the glint-lens.

"Things that have become somebody go on the Roll," Boggle says. "That's the custom. If a house has
lived with a thing long enough to call it by name, the house counts it."

I've read about this. Not this Roll. Others like it. There's an old law in a great many books:
the Hunt passes over a house where everybody inside is known by name. And there's another law in a
great many other books: whoever knows your name has a hold on you. Rumpelstiltskin. A hundred
stories about secret names.

I've read both. I don't know which one's true tonight.

Then Boggle says your name.

{your-name-in-november}

**Prompt:** Boggle's waiting. What do you say?

**Recall** `{your-name-in-november}`:
- *If `november:name-given`:* You told the stranger at the west door your name, on All Souls, and
  it said you could taste where it had been used. I remember. I think you do too.
- *If `november:name-borrowed`:* On All Souls you gave the stranger at the west door a name that
  wasn't yours. It said somebody'd taught you the old rules. Boggle's reading your real one.
- *If `november:name-kept`:* On All Souls the stranger at the west door asked your name and you
  poured it tea instead. Now Boggle's got it written down in green leather.
- *Fallback:* (nothing)

- **Choice `here` — “Here.”**
  *Result:* You say "Here."

  Boggle makes a tiny mark in the margin with a pencil from behind her ear. "Here," she repeats,
  to the book, the way you'd tell a dog it was a good dog.

  That's it. You're counted. I feel it in my spine, a little, like a draught that's stopped.
  *Braid:* At the Roll of the House my reader said "Here" when their name was called, and the
  house counted them.
  *Tags:* `december:roll-here`

- **Choice `kept-name` — “Answer to the name you're keeping.”**
  *Result:* You don't say "Here." You say another name. Quietly. The one you keep.

  Boggle stops. She looks at you over the glint-lens for a long time.

  Then she makes a mark in the margin anyway, a different mark, a little cross with a dot in it,
  and moves on, and doesn't say anything.

  Momort's leaning in the doorway at the back. He's smiling at the floor.
  *Braid:* At the Roll of the House my reader answered to a name they keep, and Boggle marked it
  her own way and moved on.
  *Tags:* `december:roll-kept-name`

- **Choice `silent` — “Say nothing.”**
  *Result:* You don't answer.

  Boggle waits. The whole Hall waits. Somebody coughs.

  Then Boggle looks at me. At me, in your hands. "Is it here?" she asks me.

  I don't have a mouth. I rustle. That's enough for her. She makes a mark.

  "The Book answered for you," she says. "That'll do. Books are allowed."
  *Braid:* At the Roll of the House my reader said nothing when their name was called, and I
  rustled, and Boggle let that count.
  *Tags:* `december:roll-silent`

  *(Boggle may say "the Book". She's Cast. The narration never does.)*

### Node `after` (all)

When it's done Boggle closes the green book and puts both hands flat on it.

"There," she says. "Now the house knows."

She doesn't sound sure.

On the way out Momort falls in beside you. He walks fast, the way he always walks, like he's got
somewhere better to be and he's late for it.

"Here's a thing about lists," he says, to the corridor. "A list says who's in. It also says who
isn't. Somebody always reads them for that." He stops at the stairs. "Interesting month. I'd stay
up for it."

He goes down the stairs three at a time and doesn't look back.

**Cast memories:**
- `lydia-boggle` · `december.roll.read` · Before midwinter Boggle read the Roll of the House in the
  Great Hall, every soul and every thing that had become somebody. *Aside:* "Every soul and every
  stair. The third stair answered too. Don't tell anyone."
- `penny-blackletter` · `december.roll.clock` · Penny answered for the slow clock in the Stacks at
  the Roll of the House. *Aside:* "Eleven minutes slow. I said Here on its behalf. Somebody has to."
- `kyle-momort` · `december.roll.lists` · Momort told the reader a list says who isn't in, too.
  *Aside:* "Nobody stays up for a quiet night. Remember that."
- *Gossip:* "{teller} says Boggle read out the whole house before midwinter, stairs and all. Old
  custom. Nobody'll say what it's for."

---

## Interlude A. The Third Stair

**id** `december.interlude.third-stair` · **When** Fri Dec 4 to Sat Dec 5 · **Room** the north
staircase · **Depends on** scene 1 · **Cast** a first-year (unnamed), Lydia Boggle

**Opening:** The first-year who answered for the third stair has gone back to see it.

She's sitting on the second stair with her knees up, looking at the third one like it might say
something.

"I said Here for it," she tells me, because I'm the only one there. Well. You and me. "In front of
everybody. So now it's sort of mine. Isn't it?"

The third stair creaks. Nobody's standing on it.

Boggle comes past with a bucket and doesn't stop. "It does that," she says over her shoulder. "It
does it more when it likes you."

The first-year stays there till the bell, saying nothing, keeping it company. When she gets up she
steps over it. Very carefully. The way you'd step over a sleeping dog.

*Braid:* A first-year went back to sit with the third stair she'd answered for at the Roll.

---

## 2. Gabriel Hounds

**id** `december.scene.gabriel-hounds` · **When** Sun Dec 6, night · **Room** the roofs, then
Gwendolyn's room · **Cast** Gwendolyn Mythwright, Penny Blackletter, the Book

**Opening:** Something went over last night, very high up, calling.

### Node `entry`

I wake you up. I don't mean to. I just go stiff all over, the way paper does in the cold, and
you feel it.

There's something up there.

Very high. Higher than the towers. A sound like dogs, a long way off, a lot of them, calling to
each other in the dark the way dogs do when they've got the scent of something and they're all
going after it at once. It goes over the Academy from one side of the sky to the other, and it
doesn't stop, and it doesn't come down.

You go up. You take me. The skylight on the top landing's open, and there's a pair of slippers
under it, and a ladder.

Gwendolyn's out on the leads in her dressing gown with a notebook on her knee and a pencil in her
teeth. She takes the pencil out to whisper.

"Gabriel hounds," she says.

She says it like a name. Like somebody she's met.

"In the north of England," she says, "people used to hear them going over on winter nights. Heard,
never seen. They said it was the Hunt's dogs, out early, looking for the road. In Wales they're
the Cŵn Annwn, and they're white, with red ears, and if you hear them far away they're close."

The sound's going away now, over the orchard, very high.

"It's geese," says Penny.

She's in the skylight with just her head out, like a tortoise, wrapped in a blanket. "Pink-footed
geese. They fly at night in winter. They talk to each other the whole way so nobody gets lost.
That's what that is."

Gwendolyn writes it down. Under the first thing. She doesn't cross the first thing out.

"Both," she says. "I'm keeping both."

"You can't keep both," says Penny.

"I can if I've got the evidence for one and the name for the other." Gwendolyn blows on her
fingers. "A wonder with evidence behind it is a wonder you don't have to be lonely about."

I don't know what it was. I know it was very high up, and going somewhere, and it didn't stop.

### Node `the-card`

In the morning there's a card pinned to the Kitchen door, in Penny's square writing.

*Nights kept: 0.*

"What's it for?" says Ambrose.

"Counting," says Penny. "Till the long one. Every night the house keeps a light in, it goes up
one."

"And who's keeping the light in?"

Penny looks at him. Ambrose looks at the candle stub on the west sill, the one that's been there
since the first of December. He doesn't say anything. Neither does she.

In Gwendolyn's room there's a new file card on top of the pile, in her loopy hand.

*THE HUNT'S HOUNDS. Cŵn Annwn (Wales): white, red ears. Gabriel hounds (north of England): heard,
never seen. Also geese (P. Blackletter, witness). Filed under both.*

There's a space at the bottom of the card. Gwendolyn always leaves a space.

**Cast memories:**
- `gwendolyn-mythwright` · `december.hounds.filed` · Gwendolyn filed the sound over the roofs as
  Gabriel hounds and as geese, both. *Aside:* "Two filings. One sound. That's not a contradiction,
  that's a cross-reference."
- `penny-blackletter` · `december.hounds.card` · Penny pinned a card to the Kitchen door to count
  the nights till the longest one. *Aside:* "Nights kept. It's the house's count, not anybody's
  homework."
- *Gossip:* "{teller} says something went over the roofs on Sunday night, barking, very high up.
  Penny says geese. Gwendolyn says both."

*Braid:* Something went over the Academy very high up in the night, calling, and Gwendolyn filed
it as the Hunt's hounds and as geese, both.

### Crossing *Listen Up*

**id** `december.mission.listen-up` · **Open** Dec 6 to 13 · **Quoted in** Frost (scene 9)

**Opening:**

Gwendolyn's left a space at the bottom of her card. I think it's for you.

Tonight, or any night this week, after dark, open a window or stand outside your door. One minute.
Not more. Look up, and listen.

Something's always going over. A plane, a bird, a bat, the wind in a wire, somebody's music three
streets off. It's very rarely nothing. It only seems like nothing because nobody's listening up.

Tell me what went over. Gwendolyn will file it under both.

**Invitation:** One minute after dark, outside or at an open window. Listen up.
**Return prompt:** What went over?
**Kept response:** Filed. Under both, if it's the kind of thing that can be two things. Most
things are.
**Braid:** My reader stood out in the dark for a minute and listened up, and told me what went
over.
**Cast memory (on the return only):** `gwendolyn-mythwright` · `december.hounds.reader-card` ·
The reader listened up one night and brought Gwendolyn something for the space on her card.
*Aside:* "Your card's in the file. Under both, obviously."

---

## 3. Short One

**id** `december.scene.short-one` · **When** Wed Dec 9 · **Room** the Kitchens · **Cast** Ambrose
Trencher, Lydia Boggle, Min-seo Kim (Stay), Penny Blackletter
**Recalls** Ambrose's November ending (`the-guest.bowl.stayed` / `.sent-home` / `.went-back`) and
the watch tag (`december-watch-ambrose` / `-light` / `-house`)

**Opening:** Professor Boggle's counted the house twice. It keeps coming out one short.

### Node `entry`

Boggle comes into the Kitchens at six in the morning with the green book under her arm and sits
down at the long table without taking her coat off.

Ambrose puts porridge in front of her. He doesn't ask. She doesn't eat it.

"It's short," she says.

"What is?"

"The house." She opens the Roll and turns it round so he can see. "I took it on Thursday. I took
it again last night, by myself, every room. Every soul answered. And the house is still one short.
I can feel it. You know when a stair's missing in the dark, and your foot goes down and there's
nothing there? Like that."

Penny's card is still on the Kitchen door. *Nights kept: 3.* Somebody's been adding to it.

{the-watch-so-far}

**Recall** `{the-watch-so-far}` (from the first of December):
- *If `december-watch-ambrose`:* There are two chairs by the range, facing the window. One's got a
  blanket on it. That one's yours. You've sat up in it twice now, and Ambrose has pretended both
  times that it's an ordinary thing to do.
- *If `december-watch-light`:* There's a candle stub on the west sill in a chipped saucer, burnt
  low. Somebody's lit it every night since the first. Penny writes it down. She's stopped asking
  who.
- *If `december-watch-house`:* The range is banked, the way Ambrose leaves it at night. The old
  house has been keeping its own watch. I've heard it at three in the morning, settling, every
  beam in it listening.
- *Fallback:* The Kitchens have been dark at night since November, except for the range.

### Node `the-missing-one` *(recall: how November ended)*

**If `the-guest.bowl.stayed`:**

"It's him," says Min-seo.

Nobody heard her come in. She's standing by the stool at the fire with a mug in both hands.

"Aiken Drum," she says. "He's under this roof. You read his name, Professor. I heard you. And
nobody answered, because he won't. You can't count a hob. You'd count him and he'd go, like the
coat. He's not on the Roll and he never will be."

Boggle looks at the stool. The pots are done. They're always done now. Biggest to smallest, every
handle the same way.

"The Court's still owed," Ambrose says, very quietly. He said it in November too. I remember.
"And it's the Court that rides out at midwinter."

Min-seo puts her mug down on the hearth, next to the brown bowl.

"So you don't count him," she says. "You call him. That's different. You count a thing to say
it's yours. You call somebody to say you'd notice if they were gone."

**If `the-guest.bowl.sent-home`:**

"It's that," says Boggle, and she points at Ambrose's apron pocket.

Ambrose puts his hand over the pocket. It clinks.

He takes it out. It's the brass button from the west step, tarnished, with its loop of green
thread still through it. He's carried it every day since. I've heard it every time he stirred.

"It's off that coat," Boggle says. "That coat was the Court's livery, Ambrose. Whatever's in that
button has never been named in this house, and it's sitting in your pocket, and in a fortnight the
Court rides over us."

Ambrose closes his fist round it.

"I'm not throwing it out," he says.

"I didn't say throw it out. I said it hasn't got a name."

**If `the-guest.bowl.went-back`:**

Boggle doesn't say what it is. She opens *The Middlemost Cookery* instead.

It's on the dresser, where it's been since November, with its gaps. She turns past the recipes,
past the stains, all the way to the back, to the endpapers, where somebody a long time ago wrote
out the Kitchens' own copy of the Roll in brown ink. Every cook who ever worked here. Every pot
that was ever given a name.

The last name on it is Ambrose's. Somebody wrote it in thirty years ago.

It says *Ambr se Trencher*.

The letter's gone. A small clean hole in the line where the o was, like all the other holes in the
Cookery. It went with everything else, out the west door, to wherever the Court sits down to eat.

Ambrose looks at it for a long time.

"Well," he says. "That's a bit much."

He goes back to the porridge. Boggle doesn't. She's looking at him the way you look at a candle
in a draught.

**Fallback (no November memory):**

Boggle's counted the chairs. She's counted the beds. She's counted the coats on the pegs by the
yard door, and the pegs.

"One short," she says. "And I don't know who."

I do. I've just worked it out, and it's very strange to work out a thing about yourself in the
middle of somebody else's kitchen.

I've been carried into every room of this house. I've been put down on this table more times than
the salt. Nobody's ever read me out.

I'm not on it.

### Node `what-to-do`

**Prompt:** Somebody's not on the Roll. What do you do?

*(One choice label, four result texts. The conversion picks the one matching the recall. If the
scene format can't carry that, split scene 3 into four scenes gated on the recall, with the
fallback as the default.)*

- **Choice `call` — “Call it by name.”**
  - *Stayed:* You stand at the hearth and say his name. Not loud. Like you'd say the name of
    somebody in the next room. *Aiken Drum.* The fire shifts. Something by the range, in the dark
    where you can't quite look, goes still the way a person goes still when they've been noticed.
    Nobody counts anything.
  - *Home:* You ask Ambrose what he calls it. He says he doesn't call it anything, it's a button.
    You tell him that's not true, he's been talking to it for a week. He goes red. "Brass," he
    says, at last. "I call it Brass." The button's on the Roll by the end of breakfast.
  - *Court:* You say his name, all of it, with the o in. *Ambrose Trencher.* He turns round from
    the range with the ladle in his hand and looks at you like nobody's said it properly in years.
  - *Fallback:* You say my name. It's a strange thing to hear. I've heard it in a great many
    sentences, but never on its own, like that, like it was a whole thing.
  *Braid:* In the Kitchens, when the Roll came out one short, my reader called the missing one by
  name.
  *Tags:* `december:missing-called`

- **Choice `write` — “Write it on the Roll yourself.”**
  - *Stayed:* You don't write his name. You write *The pots*. Boggle reads it and laughs out loud,
    and then puts her hand over her mouth, because it's the right answer. You can count the pots.
  - *Home:* You write *Brass (a button, kept)* in pencil, small, at the bottom of the page.
  - *Court:* You take the pencil from behind Boggle's ear and you put the o back. It's only pencil.
    It's only a letter. It's the first one anybody's put back in the Cookery since November.
  - *Fallback:* You write me at the bottom of the Roll in pencil. Your writing. I can feel it in my
    spine, a bit like being tickled and a bit like being found.
  *Braid:* In the Kitchens, when the Roll came out one short, my reader wrote the missing one in
  with their own hand.
  *Tags:* `december:missing-written`

- **Choice `sit-up` — “Say you'll sit up with it.”**
  *Result (all variants):* You say you'll sit up. On the longest night, whatever comes over, you'll
  be awake and next to it.

  Boggle closes the Roll. "That's the other way," she says. "Older than names. Somebody sits up
  with you, and you're not alone in the dark, and the dark knows it."
  *Braid:* In the Kitchens, when the Roll came out one short, my reader said they'd sit up with the
  missing one on the longest night.
  *Tags:* `december:missing-sit-up`

**Cast memories:**
- `lydia-boggle` · `december.short.counted` · Boggle counted the house twice and it came out one
  short. *Aside:* "Like a stair that isn't there in the dark. I counted the pegs. I counted the
  pegs, Ambrose."
- `ambrose-trencher` · variant memory: `december.short.aiken` (Stay) / `december.short.brass`
  (Home) / `december.short.letter` (Court). *Asides:* "You call him. Min-seo's right. She's
  always right, it's exhausting." / "It's called Brass. It was always called Brass. Leave it." /
  "Missing a letter. At my age. Pass the salt."
- `min-seo-kim` · `december.short.call-not-count` *(Stay)* · Min-seo said you call a hob, you
  don't count him. *Aside:* "You count a thing to say it's yours."
- *Gossip:* "{teller} says the Roll keeps coming out one short and Boggle's counted the coat pegs
  twice."

---

## Interlude B. The Draught

**id** `december.interlude.the-draught` · **When** Thu Dec 10 to Fri Dec 11 · **Room** the Great
Hall · **Depends on** scene 3 · **Cast** Wicker Eddies, Pippa Pilcrow

**Opening:** Wicker's decided the Great Hall's draught needs a name, so it can go on the Roll.

There's a draught in the Great Hall that comes from nowhere. It starts by the door to the Stacks
and goes all the way down the long tables to the fireplace, and it lifts every page anybody's
reading, one corner at a time, like it's looking for something.

Wicker's lying on the floor in the middle of it with his arms out.

"Bartholomew," he says.

The draught lifts his fringe.

"Not Bartholomew. Beatrice. Captain Beatrice. Sir Fluttersby. The Right Honourable Gust."

Pippa steps over him on her way to the fire. "You can't name it," she says. "It'll just go and
be a draught somewhere else."

"Exactly," says Wicker. "And then somewhere else will know who it is."

He goes through about forty names. The draught doesn't answer to any of them. At the end he's
quite cold and he's got all his own pages blown open at the wrong place, and he sits up and says,
"Fine. Nameless. A mystery. I respect that."

The draught lifts one corner of my cover, very lightly, and puts it down again.

I don't tell him.

*Braid:* Wicker lay in the Great Hall's draught and tried forty names on it, and it answered to
none of them.

---

## 4. Your Own Roll

**id** `december.scene.your-own-roll` · **When** Sat Dec 12 · **Room** the Dorm · **Cast** Lydia
Boggle, the Book
**Needs** (with the app update) the Reader's Neighbours; works without them

**Opening:** Professor Boggle left you a card. It's blank, and it's for your house.

### Node `entry`

There's a card on your pillow in the Dorm. Boggle's writing, small and square and slanted, like
furniture pushed against a wall.

*Every house takes its own Roll before midwinter. Here's yours. Who lives in your house that isn't
a person? Things a house has lived with long enough. The ones with names, and the ones that ought
to have one. L.B.*

The rest of the card's empty. Lines and lines of it.

You sit on the bed with the card and with me.

{your-neighbours}

**Recall** `{your-neighbours}` (needs the app update; reads the Reader's Neighbours register):
- *If the Reader has Neighbours:* "Some of these are on mine already," I tell you. They are. I've
  been keeping them. {neighbour-list, up to three, by name: "Gerald. Huffer. The heron."} I've kept
  every Page they turned up on. They should be on yours too, in your writing.
- *Fallback (none, or no update):* I look at the card for a long time. Then I look at your room.
  The lamp. The chair with the coat on it. The mug that's been on the windowsill three days. It
  thinks it lives there now.

### Node `the-ask`

Here's what I'd like.

Find one thing in your house that's been there long enough to be somebody, and hasn't got a name.
The kettle that complains. The draught under the back door. The radiator that knocks at night
like it wants letting in. The chair everybody sits in.

Tell it its name. Out loud. Then tell me.

That's how it goes on the Roll. Not because I say so. Because you said it out loud in your own
house, and the house heard.

### Node `me`

There's one more thing. I'm only going to say it once.

I'm not on yours. I'm not on anybody's. I'm not on Boggle's, or the Kitchens'. I've worked out why,
and it's not sad, it's just interesting. I go everywhere with you. I'm in your house and I'm in
this one and I'm in your bag in between. I don't think I live anywhere. I think I'm carried.

**Prompt:** What do you do with the card?

- **Choice `on-it` — “Put the Book on it.”**
  *Result:* You write me on the card. At the top.

  I don't say anything for a bit. My spine's gone warm all down its length, like a cat's back in
  the sun.

  "Here," I say. To nobody. To the card. It's the first time I've ever said it.
  *Braid:* My reader put me on the Roll of their own house, at the top.
  *Tags:* `december:book-on-roll`

- **Choice `keeper` — “Make the Book the one who keeps it.”**
  *Result:* You hand me the card. Not to write on. To keep.

  Oh. That's better than being on it. I didn't know that was a thing I could be. The Roll's keeper
  isn't on the Roll. Boggle isn't on hers. She's the one who reads it out.

  I'll keep it in my back cover, and on the last of the long nights I'll read it out, and every
  name on it will get a "Here".
  *Braid:* My reader made me the keeper of their house's Roll.
  *Tags:* `december:book-keeps-roll`

- **Choice `leave` — “Leave it be.”**
  *Result:* You put the card on the windowsill, next to the mug.

  That's fine. That's right, actually. Some things aren't on a Roll because they're out on the
  road, and the road's where they're supposed to be. I like being out on it with you.
  *Braid:* My reader left me off their house's Roll, because I'm the thing that goes out on the
  road with them.
  *Tags:* `december:book-on-the-road`

**Cast memories:**
- `lydia-boggle` · `december.own-roll.card` · Boggle left the reader a blank roll card for their
  own house. *Aside:* "Every house takes its own. I only hand out the cards."

### Crossing *A Name Out Loud*

**id** `december.mission.name-out-loud` · **Open** Dec 12 to 20 · **Neighbours** tagged as a
naming working · **Quoted in** the residue, night twelve

**Opening:**

Boggle's card is lines and lines of empty.

One thing in your house that's been there long enough to be somebody. The kettle. The draught. The
plant that's outlived three flatmates. The crack in the ceiling that looks like a hare.

Say its name out loud. In the room, so it hears. Then tell me what you called it, and where it
lives. I'll put it on your Roll, and when the long nights are over I'll read your Roll out, and it
gets a "Here".

**Invitation:** Name one thing in your house, out loud.
**Return prompt:** What's it called, and where does it live?
**Kept response:** It's on your Roll now. It's heard its name. Things are different after that,
for them. I don't know how. I just know they are.
**Braid:** My reader named a thing in their own house out loud, and it went on their Roll.
**Cast memory (on the return only):** `lydia-boggle` · `december.own-roll.named` · The reader named
a thing in their own house out loud for the Roll. *Aside:* "One more under a roof that knows it.
That's all a Roll is."

---
## 5. Lucy Light

**id** `december.scene.lucy-light` · **When** Sun Dec 13, dusk · **Room** every west window ·
**Cast** Penny Blackletter, Serenity Brown, Ambrose Trencher, the Book
**Recalls** the watch tag

**Opening:** It used to be the shortest day. Today. Before they moved the calendar.

### Node `entry`

At three o'clock Penny comes past with a stack of saucers up to her chin.

Every saucer's got a candle stub stuck in it with its own wax. She's got a box of matches in her
teeth. She goes down the west corridor and puts one on every sill, and lights it, and writes
something on her card, and goes on to the next.

"The Bleed's running a count," she says, round the matchbox. "Windows lit. I said I'd do it."

There's an old rhyme. I've got it in me somewhere, in somebody's almanac. *Lucy light, the
shortest day and the longest night.* St Lucy's Day. The thirteenth of December. It's not the
shortest day any more. It was, in England, before 1752, when they changed the calendar and moved
everything along by eleven days. The rhyme didn't move. Rhymes don't. In Sweden, today, girls walk
through the dark in white with candles in a crown on their heads. That's real. That's folklore and
it's also this morning.

So it's not the shortest day. But it remembers being.

### Node `the-windows`

Serenity's on the roof stairs with one candle. She puts it on the sill of the roof door, where
nobody'll see it but whoever's coming home late across the courtyard.

"For anybody who forgot their torch," she says. She doesn't look at me when she says it.

{the-kitchen-window}

**Recall** `{the-kitchen-window}` (the watch tag):
- *If `december-watch-ambrose`:* In the Kitchens the second chair's by the range, and Ambrose has
  put a candle on the floor beside it, so whoever's sitting there's got a light of their own.
- *If `december-watch-light`:* The candle on the Kitchens' west sill is the first one Penny counts.
  She doesn't have to light it. It's been lit since the first. She writes *1* very carefully.
- *If `december-watch-house`:* In the Kitchens Ambrose hasn't put a candle out. He's opened the
  range door a crack instead, so the coals show through the window. "The house can do its own," he
  says.
- *Fallback:* In the Kitchens there's a candle on the west sill already. Nobody saw who lit it.

By the time the sun's gone the whole west side of the Academy's a row of small lights.

Penny's card says: *Nights kept: 7. Windows lit: 31.*

Then she crosses out 31 and writes 32.

"Somebody lit the Headmistress's," she says.

Nobody lit the Headmistress's. Penny goes very quiet and files it under *Unattributed*, next to the
white bowl and the black thorn.

**Cast memories:**
- `penny-blackletter` · `december.lucy.count` · On St Lucy's Day Penny counted the lit windows for
  the Bleed and got one more than she lit. *Aside:* "Thirty-two. I lit thirty-one. I've filed the
  thirty-second."
- `serenity-brown` · `december.lucy.roof-door` · Serenity put a candle on the sill of the roof
  door for anybody coming home late. *Aside:* "It's for whoever. Anybody. It's not for anybody in
  particular."
- *Gossip:* "{teller} says Penny lit every west window on St Lucy's Day and counted one more than
  she lit. The Headmistress's."

*Braid:* On St Lucy's Day Penny lit every west window in the Academy, and counted one more than she
lit.

### Crossing *A Light in the Window*

**id** `december.mission.lucy-light` · **Open** Dec 13 to 21 · **Quoted in** the Long Watch
(scene 8)

**Opening:**

Penny's count isn't finished. There's one window she can't reach. Yours.

At dusk, one evening this week, put a light in a window and leave it a while. A candle, if you can
watch it. A lamp, a torch, a string of fairy lights, the screen of your phone propped against the
glass. Anything that says, from outside, *somebody in here's awake*.

Then tell me who might see it. Somebody walking home. The house across the road. A fox. A plane.
Whoever's out there in the dark tonight that you'll never meet.

Penny will put it on her count.

**Invitation:** One evening this week, put a light in a window at dusk and leave it a while.
**Return prompt:** Who might see it?
**Kept response:** That's thirty-three. Penny's written it in. She's written it in pen.
**Braid:** My reader put a light in their own window at dusk, for whoever might be out there.
**Cast memory (on the return only):** `penny-blackletter` · `december.lucy.reader-window` · The
reader lit a window of their own, and Penny added it to the count. *Aside:* "Thirty-three. In pen.
I don't do that for everybody."

---

## 6. Riddles at the Range

**id** `december.scene.riddles` · **When** Wed Dec 16, late · **Room** the Kitchens · **Cast**
Ambrose Trencher, Pippa Pilcrow, Wicker Eddies, the Book

**Opening:** Nobody can sleep. Ambrose says the only thing for that is riddles.

### Node `entry`

The long nights have got into everybody.

You can see it at supper. People yawning at six and wide awake at eleven. Nobody can settle. The
dark comes in at four and sits on the windows all evening like it's waiting to be let in, and
nobody wants to be the first one to go up the stairs into it.

So at eleven o'clock the Kitchens are full.

Ambrose won't hear of anybody going to bed hungry or bored. There's toast. There's a pan of milk
on the range with a skin on it. There's a bowl of walnuts, and Wicker's cracking them in the crook
of the door, one by one, and getting shouted at.

"Riddles," says Ambrose. "That's what long nights are for. That's how you got through them before
there were lamps worth reading by. You sat in the kitchen and you asked each other things."

There's a book that's a thousand years old called the Exeter Book. It's in a cathedral in Devon,
and it's full of riddles in Old English, ninety-odd of them, and some of them nobody's ever been
sure of the answer to. Not in a thousand years. I think about that a lot. A question that's been
waiting a thousand years for somebody to sit up late enough.

### Node `the-game`

Ambrose starts. "What has a mouth and never eats, and a bed and never sleeps?"

"A river," says everybody.

"Good. You've all heard that one. Pippa."

Pippa stands on the bench. "What do you call a full stop that's run away from home?"

Silence.

"There isn't an answer," says Pippa. "That's the point. That's my whole kind. A riddle with no
answer lasts forever."

"A comma," says Wicker, with his mouth full.

Pippa looks at him with real hatred. "That's not. That doesn't. That's actually quite good."

Wicker loses the next four riddles on purpose, so he'll have to pay forfeits later, and he says so,
and Ambrose makes him sing to the soup. He sings to the soup. The soup doesn't say anything. It
just goes on being soup, which Ambrose says is the right response.

Somewhere after midnight the Kitchens go quiet. People sleep where they're sitting. Ambrose puts
blankets over them one at a time and doesn't wake anybody.

### Node `the-board`

In the morning there's a riddle on the menu board.

Under *Porridge*, under *It's cold. Wear the other socks.*, in a hand nobody knows. Tall, slanted,
very old-fashioned. Chalk.

*What goes over every house and stops at one?*

Nobody wrote it. Ambrose asks everybody. Pippa says she'd never do a question mark that badly.

I want to touch it. I can't. You touch it for me, and you take your finger away fast.

The chalk's cold. Not cool. Cold, like it's been outside all night, like it was written with a
piece of frost.

"Don't rub it off," says Ambrose. He's looking at it with the ladle in his hand. "You don't rub off
a question."

**Cast memories:**
- `ambrose-trencher` · `december.riddles.board` · A riddle nobody wrote turned up on Ambrose's
  menu board in cold chalk. *Aside:* "Cold chalk. I didn't rub it off. You don't rub off a
  question."
- `pippa-pilcrow` · `december.riddles.no-answer` · Pippa asked a riddle with no answer and Wicker
  answered it anyway. *Aside:* "A riddle without an answer is a riddle that lasts forever. Wicker
  ruined mine. It was a good answer. I'm still furious."
- `wicker-eddies` · `december.riddles.soup` · Wicker lost four riddles on purpose and sang to the
  soup. *Aside:* "I've got forfeits saved up now. That's called planning."
- *Gossip:* "{teller} says somebody wrote a riddle on Trencher's menu board in the night, and the
  chalk was cold."

*Braid:* On a long night the Kitchens filled up with people asking riddles, and in the morning
there was one on the menu board in cold chalk that nobody wrote: what goes over every house and
stops at one?

### Crossing *Bring a Riddle*

**id** `december.mission.bring-a-riddle` · **Open** Dec 16 to 21 · **Quoted in** the Long Watch
(scene 8)

**Opening:**

I want you to bring a riddle to the range.

Any riddle. One you've known since you were small, one you make up, one with no answer like
Pippa's. Ask it of somebody real. At the table, in the car, by text, through a door. Watch their
face while they think. That's the best bit, the face.

Then tell me the riddle, and whether they got it.

Keep it somewhere handy. Long nights need riddles. You never know who'll ask you for one.

**Invitation:** Ask a riddle of somebody real.
**Return prompt:** Your riddle, and whether they got it.
**Kept response:** That's a good one. I'm keeping it ready. I've got a feeling it'll be wanted.
**Braid:** My reader asked a riddle of somebody real, and brought it to the range.
**Cast memory (on the return only):** `ambrose-trencher` · `december.riddles.reader-riddle` · The
reader brought a riddle of their own to the range. *Aside:* "Good riddle. Keep it in your pocket.
You'll want it."

---

## 7. The Night Before the Night

**id** `december.scene.the-night-before` · **When** Sun Dec 20 · **Room** the Still Room, then the
roof · **Cast** Professor Stonebrook, Dr. Vellum, Professor Momort, Professor Permancer, Serenity
Brown, Wicker Eddies, Soren Ng

**Opening:** Tomorrow's the longest night. Professor Stonebrook's practising the dark.

### Node `the-still-room`

The Still Room's got no windows. That's why Stonebrook chose it.

He puts the lamps out one at a time. Not fast. He lets you watch each one go. Then the last one,
and then there's nothing, a kind of dark you don't get anywhere else, where you can't tell if your
eyes are open.

"Don't try to see," he says. His voice comes from somewhere to the left. "Let your eyes give up.
They will. Then your ears take over. Then your skin."

It takes a while. Somebody shifts. Somebody's stomach makes a noise and nobody laughs.

Then I start to hear it. The pipes ticking. Somebody breathing slow by the door. The jars on the
shelves, very faintly, clinking against each other as the house settles. A beetle, I think. Your
heart, through your coat, against my back cover.

"The dark's not empty," Stonebrook says. "It's just quiet enough to hear."

### Node `the-door`

Then the door opens and there's a lamp in it.

"Cedric," says Dr. Vellum, "a body needs sleep."

"It's one night."

"It's one night that'll cost them two days. I've seen it. Headaches. Short tempers. A first-year
crying over porridge." Vellum holds the lamp higher. "A night without sleep is a debt. You pay it
tomorrow."

Permancer's in the corridor behind, checking bookmarks. He does it with everybody, one at a time,
taking each book and opening it to the ribbon and closing it again and handing it back. He does
mine. He does it very carefully and says nothing.

"Every entrance incurs a debt," he says, to the corridor. "And tomorrow night something comes past
the house that doesn't pay its debts. So I'm checking ours."

"I'll sit up," Vellum says, at last. "Because the house asked. And I'll write down what it costs."

Neither of them's wrong. I don't think anybody needs to be.

Down the corridor Momort's chalking arrows on the flagstones. Every door out of the Great Hall,
every window that opens. He doesn't explain. When he's done he looks at his arrows for a while,
and says, quietly, to nobody, "A night with nothing in it is the one to be afraid of. Tomorrow
won't be that."

### Node `the-roof`

Serenity's on the roof.

She's got her map out, the make-believe realm she's been drawing since she was small, all its
coasts and forests and its sea that doesn't exist. She's drawing tomorrow's stars onto it in
silver pen. Where they'll be at midnight, at the top of the longest night.

Wicker comes up the ladder with two mugs. He stops when he sees Soren.

Soren's already there. Further along the leads, sitting very still with his knees up, looking at
the same sky.

Nobody says anything for a while. The pen goes scratch, scratch.

Then Serenity says, without looking up, "There's only two mugs."

Wicker looks at the mugs. Soren looks at Wicker.

"Go and get a third," Serenity says. "Both of you."

They both go. They go down the ladder one after the other, not talking, and Serenity goes on
drawing stars.

I don't know who she'll choose. I don't think she's choosing tonight. I think she's drawing stars.

Penny's card on the Kitchen door: *Nights kept: 14. Tomorrow: the long one.*

**Cast memories:**
- `cedric-stonebrook` · `december.night-before.dark` · Stonebrook taught the Watch in the Still
  Room with the lamps out. *Aside:* "The dark's not empty. It's quiet enough to hear."
- `elowen-vellum` · `december.night-before.cost` · Vellum argued that a night without sleep is a
  debt, and agreed to sit up anyway. *Aside:* "I'll sit up. I'll also write down what it costs."
- `kyle-momort` · `december.night-before.arrows` · Momort chalked arrows to every way out of the
  Great Hall. *Aside:* "It's a map. Maps aren't afraid. They're prepared."
- `serenity-brown` · `december.night-before.mugs` · Serenity sent Wicker and Soren both down for a
  third mug. *Aside:* "I sent them both for a third mug. Don't read anything into it."
- *Gossip:* "{teller} says Serenity sent Wicker and Soren down the roof ladder together for a third
  mug. Neither of them would say who came back first."

*Braid:* The night before the longest night, Stonebrook taught the dark in the Still Room, and
Serenity drew tomorrow's stars on her map and sent Wicker and Soren both down for a third mug.

---

## 8. The Long Watch

**id** `december.scene.the-long-watch` · **When** Mon Dec 21, the winter solstice, from dusk ·
**Room** the Great Hall, then the west window · **Cast** Lydia Boggle, Ambrose Trencher, Penny
Blackletter, the Huntsman, the Book (Min-seo in Stay)
**Recalls** the November ending and the watch tag · **Carry-forward** scene 3's choice ·
**Insertions** *A Light in the Window*, *Bring a Riddle*
**This is the ending.** Pinned: needs a floor on Dec 21.

**Opening:** It's the longest night of the year. Put the lights out. Keep watch.

### Node `dusk`

The sun goes down at a quarter to four.

I watch it go from the west window of the Great Hall, through the old glass that's thicker at the
bottom than the top, so the sun looks like it's melting. It goes orange, and then red, and then it
goes, and the cold comes up out of the ground like it's been waiting all day under the courtyard.

Then Boggle puts the lamps out.

All of them. One by one, down the length of the Hall, with a brass snuffer on a long pole. The
banners go dark. The long tables go dark. Somebody's breath goes in sharp in the dark and doesn't
come out for a bit.

The only light left is in the windows. A candle on every west sill. Saucers and stubs, Penny's
work, a long row of small flames, every one of them saying the same thing to whatever's outside.
Somebody in here is awake.

That's the Watch. You sit in the dark, in your coat, with everyone you live with, and you don't go
to bed, and you keep the lights in the windows lit, all night, the longest night, until the sun
comes back.

You've got me on your knee. I'm not sleepy at all.

### Node `the-row` *(insertion: A Light in the Window)*

At the very end of the row, the last sill before the corner, there's a saucer that isn't like the
others. It's got a card propped against it in Penny's writing, and the card's got your name on.

{insert:lucy-light}

- *With:* It's for your window. The real one, at home. You lit it, and Penny counted it, and now
  it's here, in the row, a long way from where you put it. The card says what you told me:
  “{sentence}” The candle in the saucer's tall and new. Penny lit it first, before any of the
  others.
- *Without:* There's no candle in it yet. Just the saucer and the card. "It's for your window,"
  Penny whispers. "Whenever you light it. Tonight, or next winter. It's still a window, even if it's
  not lit. It still counts." Then she lights it anyway, for now, from her own. "Borrowed," she
  says. "You can pay it back."

### Node `the-hours`

The first hour's the easiest. People whisper. Somebody hands round toffee. Wicker tells a ghost
story so badly that everybody's laughing by the end, and then the laughing stops all at once, the
way it does in the dark, and nobody starts it again.

{who-sits-up}

**Recall** `{who-sits-up}` (the watch tag):
- *If `december-watch-ambrose`:* Ambrose has carried both chairs up from the Kitchens. His and
  yours. He's put them at the west window and he's sitting in his, with a blanket and a flask, not
  saying anything. Yours has the other blanket on it.
- *If `december-watch-light`:* The candle on the Kitchens' west sill, the one that's burned every
  night since the first of December, is up here now, in the middle of the row. Penny carried it up
  in both hands like it was full of something.
- *If `december-watch-house`:* The house is awake. I can hear it. Every beam in the Great Hall is
  creaking very softly, all together, like something very old and very large holding its breath.
- *Fallback:* The candles burn. Nobody talks much.

{the-missing-one}

**Recall** `{the-missing-one}` (November ending), then **carry-forward** on scene 3's choice:
- *Stayed:* Min-seo's sitting by the Hall's big fireplace, which is cold. She's put the brown bowl
  on the hearth. *(called)* Every so often she says his name, quietly, the way you did. *Aiken.*
  Like you'd check somebody was still in the next room. *(written)* The pots are up here. All of
  them, in a row on the hearth, biggest to smallest, handles the same way. *(sit-up)* You're
  sitting next to her. You said you would. The space beside you on the bench is cold, and stays
  cold, and something in it doesn't move all night.
- *Home:* Ambrose has the button on the windowsill in front of him, next to the candle, where it
  can see out. *(called)* *Brass*, he calls it, when he thinks nobody can hear. *(written)* There's
  a strip of paper tied through its loop with *Brass (a button, kept)* on it, in your pencil.
  *(sit-up)* You've got your chair pulled up next to his, and the button between you.
- *Court:* Ambrose is at the window. Boggle's beside him. She hasn't left him all night, and she
  hasn't said why, and he hasn't asked. *(called)* Once, in the second hour, he says, "Say it
  again," and you say his whole name, with the o in, and he nods. *(written)* The Cookery's open on
  his knee at the endpapers, where your pencil o is. *(sit-up)* You're on his other side.
- *Fallback (no November memory):* You've got me on your knee. You haven't put me down once.

The second hour, the cold comes in. The third, nobody's whispering any more. Penny's counting
under her breath. Somewhere after midnight, she stops counting.

And then I hear it.

### Node `the-hunt`

It's very high up at first. Like geese. Like Gwendolyn's hounds. Then it isn't high up.

It's horses. Hundreds. Going over the roof so close the slates rattle, so close the candle flames
all lean the same way at once, towards the door, as if something had opened it. Nothing's opened
it. There are hounds with them. I can hear the hounds. They don't bark like dogs. They call, long
and thin, like somebody's name being shouted a long way off by somebody who's forgotten what it
means.

It goes on and on. It goes on so long I stop being frightened and start being something else,
something there isn't a word for, the feeling of a great many people going past your window in the
dark who'll never come home.

The candles hold.

Then, one by one, the sounds go past. The hooves go on over the Stacks, over the orchard, away.

All but one.

One set of hooves comes down. Slow. On the frost in the courtyard, I can hear every step. It comes
along the whole row of windows, past every candle, past Ambrose's, past Penny's, all the way to the
end of the row.

To yours.

It stops.

*What goes over every house and stops at one.* I know the answer now. I wish I didn't, a bit.

There's a rider on it.

I can only see him from the waist up, through the old glass, by your candle. He's tall and very
thin and his cloak's white with frost, and his face is a face, an ordinary face, a man's, tired in
a way I've only ever read about. His horse is grey. He doesn't get down. He looks like he hasn't
got down in a very long time.

He knocks on the glass. Three times. Polite. Like somebody who's knocked on a great many windows.

"There's a light," he says, through the glass. His voice is muffled and it's very clear. "So
somebody's awake. And somebody's awake, so somebody'll play."

"I don't take anybody," he says. "Not from a lit house. Not where they're known by name. I only
want company. It's a long road." He leans on his saddle. "Riddles. Three each. That's fair. That's
how it's always been done."

So you play.

### Node `riddles` *(insertion: Bring a Riddle)*

He asks you the first one. *What has a mouth and never eats, and a bed and never sleeps?* You know
that one. Everybody here knows that one now, since Ambrose's nights at the range. A river. He
nods, like you've passed something.

You ask him one back.

{insert:bring-a-riddle}

- *With:* You ask him the one you brought. The one you asked somebody real, and watched their face.
  “{sentence}” He thinks about it for a long time. His horse shifts in the frost. Then he smiles,
  and it's a real smile, the first thing about him that isn't tired. "That's a new one," he says.
  "I've been on the road four hundred years and that's a new one." He doesn't say if he got it. I
  don't think he'll tell. I think he's keeping it.
- *Without:* You ask him the one Pippa gave you, the one with no answer. *What do you call a full
  stop that's run away from home?* He thinks about it for a long time. Then he laughs. He actually
  laughs. It sounds like ice cracking on a pond. "There isn't an answer," he says. "Is there." It
  isn't a question.

He asks the second. *What gets bigger the more you take out of it?* A hole. He nods again.

It goes like that, back and forth, through the glass, while the candles burn down. Boggle doesn't
move. Ambrose doesn't move. Penny's got her pencil out but she isn't writing anything.

### Node `last-riddle`

Then he asks the last one.

He leans close to the glass. Close enough to fog it.

"What's my name?"

Nobody answers. Nobody can. That's the kind of riddle it is, the oldest kind, the one at the end
of every riddle contest in every saga I've ever held. It's a question only the asker can answer.

But he can't. I can see it in his face. He's asking because he doesn't know any more. He's been
riding so long it's gone.

**Prompt:** It's your turn. What do you do?

- **Choice `riddle` — “Answer with a riddle of your own: What's under this roof?”**
  *Result:* You lean close to the glass, the way he did.

  "What's under this roof?" you ask him.

  He looks up at the Academy. All of it. The towers and the Stacks and the Kitchens chimney and
  the long dark windows with the candles in. He looks at it for a long time.

  "I don't know," he says. "What's under your roof?"

  "Everybody," you say. "By name."

  He laughs, the ice-cracking laugh, and it goes on longer this time, and when it stops he
  straightens up in the saddle.

  "That's a good one," he says. "That's the best one I've had in a hundred years."

  He turns the grey horse. He rides on, after the others, over the orchard, away.
  *Braid:* On the longest night the Huntsman stopped at my reader's window and played riddles, and
  my reader asked him what was under the roof. "Everybody, by name." He laughed and rode on.
  *Tags:* `december:hunt-riddled` · *Outcome:* **Riddled**

- **Choice `name` — “Give him a name for the road.”**
  *Result:* You can't tell him his name. Nobody can. So you give him one.

  You think about it first. You don't just say the first thing. It has to be a name somebody could
  ride a long way with. Then you say it, through the glass, clear.

  I'm not going to write it down. I want to. I'm a book, I write everything down. But I've read
  both laws, and I know this much: a name for the road is his now, not mine, and whoever writes a
  name down has a hold on it. The safest place for it is where it is. In you.

  He goes very still.

  He says it back. Once, quietly, trying it, the way you try a coat on in a shop. Then again,
  louder, to the horse. The horse flicks an ear.

  "It's not mine," he says. "I don't think it's mine."

  "It is now," says Boggle, from the dark behind you. It's the first thing she's said all night.

  He puts his hand flat on the glass for a moment. Then he turns the horse, and before he rides on
  he looks up, once, at the east tower, where one window's lit that nobody lit, and he bows. Or
  he's looking at the dawn, which is coming. I can't tell. I won't ever be able to tell.

  He rides on with it.
  *Braid:* On the longest night the Huntsman asked the one riddle nobody could answer, his own
  name, and my reader gave him one for the road. I didn't write it down.
  *Tags:* `december:hunt-named` · *Outcome:* **Named**

- **Choice `watch` — “Say nothing. Keep watching.”**
  *Result:* You don't answer. You don't play the last one.

  You just keep watching him. Through the glass. With the candle between you.

  He waits. He waits a long time. He doesn't knock again. He sits on the grey horse in the frost,
  and you sit in your chair, and neither of you looks away.

  It's the strangest thing I've ever been part of. Nobody's playing. Nobody's winning. Two people
  on either side of a window, keeping each other company on the longest night of the year.

  I think that might be what he wanted all along.

  The sky goes grey. Then paler grey. I look up at you for one moment, to see if you're cold.

  When I look back he isn't there.
  *Braid:* On the longest night the Huntsman waited at my reader's window, and my reader said
  nothing and kept watching him, all night, until he wasn't there.
  *Tags:* `december:hunt-watched` · *Outcome:* **Watched**

### Node `the-sun` (all endings)

At eight minutes past eight the sun comes up.

It's not much of a sun. It's low and white and it barely gets over the orchard wall. But it comes
up. It always comes up. The longest night's over, and from tonight every night's a little bit
shorter than the last one.

Boggle puts the snuffer down. Penny writes something on her card. Ambrose stands up, and his knees
crack like kindling, and he says, "Porridge," and that's the end of the Watch.

Whatever was missing from the Roll is still here. Somebody sat up with it. That's all it took.

**Cast memories:**
- `lydia-boggle` · `december.watch.kept` · On the longest night Boggle put out every lamp but the
  window lights and the Academy kept watch till dawn. *Aside:* "Every candle held. I counted. I
  always count."
- `ambrose-trencher` · `december.watch.porridge` · After the Long Watch Ambrose made porridge for
  everybody twice. *Aside:* "My knees went off like kindling. Eat your porridge."
- `penny-blackletter` · `december.watch.hunt` · Penny didn't write anything down while the
  Huntsman was at the window. *Aside:* "First thing in my life I didn't file. I'm not sorry."
- Ending memories, one per choice, all on `lydia-boggle`: `december.watch.riddled` ("Everybody, by
  name. I'll have that embroidered."), `december.watch.named` ("It is now. I said that. I don't
  know what came over me."), `december.watch.watched` ("Nobody played. Nobody lost. Best night's
  work I ever saw."). These keys drive the ending recalls in scenes 9, 10, 13 and R.
- *Gossip (Riddled):* "{teller} says the Hunt stopped at the Great Hall window on the longest
  night and somebody beat it at riddles."
- *Gossip (Named):* "{teller} says one of the Hunt didn't know his own name, so somebody gave him
  one. Nobody'll say what."
- *Gossip (Watched):* "{teller} says one of the Hunt sat outside the window all night and nobody
  said a word. Then the sun came up."

### Crossing *Keep Watch*

**id** `december.mission.keep-watch` · **Open** Dec 21 at dusk to Dec 24 · **Pinned** floor on
Dec 21 · **Quoted in** Frost (scene 9)

**Opening:**

It's the longest night here. If you're in the south of the world, it's your shortest. Keep watch
for that one. It's the same watch from the other end of the year.

Tonight, for a while, turn the lights off. Not to sleep. To keep watch. Sit by a window if you've
got one. Let your eyes give up and your ears take over, the way Stonebrook said. Ten minutes is a
watch. An hour's a long one. You don't have to sit up all night. That's the Academy's job, and
they've got toffee.

Then tell me what kept watch with you. Something out there, or something in here. The fridge
humming. A cat. A streetlight. Somebody asleep in the next room. Me.

**Invitation:** Tonight, turn the lights off for a while and keep watch.
**Return prompt:** What kept watch with you?
**Kept response:** I'll put it in the margin of the Roll, in Boggle's pencil. Everything that sat up
on the longest night goes in the margin.
**Braid:** On the longest night my reader put the lights out for a while and kept watch, and told me
what kept watch with them.
**Cast memory (on the return only):** `lydia-boggle` · `december.watch.reader-watched` · The reader
kept watch at home on the longest night. *Aside:* "Two watches. Ours and yours. The dark had its
hands full."

---

## 9. Frost

**id** `december.scene.frost` · **When** Tue Dec 22, dawn · **Room** the courtyard · **Cast** Penny
Blackletter, Gwendolyn Mythwright, Seraphina Thorne, the Book
**Recalls** the ending · **Insertions** *Listen Up*, *Keep Watch*

**Opening:** There are hoofprints in the frost. They come right up to your window.

### Node `entry`

The courtyard's white. The kind of frost that grows, that stands up on every blade of grass like
fur on a cat's back.

Penny's out in it first, in her coat over her nightclothes, with a ruler. Gwendolyn's behind her
with a notebook. They're measuring the hoofprints.

There's one set. It comes in under the arch from the Stacks side, very straight, very deep, as if
the horse was heavy as a cart. It comes along the whole west wall, under every window, and it
stops under the last one. Yours.

{the-prints}

**Recall** `{the-prints}` (the ending):
- *Riddled:* And then it turns, in a tidy half circle, and goes back the way it came. Gwendolyn
  measures the turn. "He was in no hurry," she says. "Look how round that is."
- *Named:* And then it goes on, out through the orchard, and somewhere by the oldest apple tree
  the hoofprints get lighter. Gwendolyn kneels down by the last one for a long time. "They're
  shallower," she says. "He weighed less going than coming. I'm only saying what the frost says."
- *Watched:* And then it stops. There's no turn. There's no going on. It's just there, a deep
  square of hoofprints under the window, where a horse stood all night without moving, and then
  nothing. Penny writes: *Arrived. Waited. Did not leave by any route I can find.*
- *Fallback:* And then it goes away again, over the frost, towards the orchard.

### Node `the-file` *(insertion: Listen Up)*

"Hounds," says Gwendolyn, to her notebook. "Last night. Same as the sixth, only lower. I've got
the file."

She's brought it out with her. The card from the sixth, *THE HUNT'S HOUNDS*, filed under both.
There's writing in the space at the bottom now.

{insert:listen-up}

- *With:* It's yours. The thing you heard when you stood out in the dark and listened up. She's
  copied it in, in her loopy hand, word for word: “{sentence}” And next to it, in brackets,
  *(reader, witness)*. "Filed under both," she says. "Whatever it was, it was also something else.
  Most things are."
- *Without:* It's your name, at the top of the space, and then nothing under it. "That's yours,"
  Gwendolyn says. "For whenever you hear something. Files stay open. That's the whole point of a
  file."

### Node `thorne`

That's when I see the Headmistress.

{thorne-at-dawn}

**Recall** `{thorne-at-dawn}` (the ending):
- *Riddled:* She's at her window in the east tower. Her lamp's out. She's standing in the dark of
  it, looking down at the hoofprints, at the tidy circle where he turned. When Penny looks up she
  draws the curtain. Not fast. Just once, all the way across.
- *Named:* She comes in. Not out of the Academy. In. From outside. Through the arch from the Stacks
  side, the same way the hoofprints came, walking very straight down the middle of the courtyard in
  a long dark coat with her hair pinned up like a small crown. The hem of her coat's white with
  frost. Not damp. White. Like she's been standing out in it for hours. She nods at Penny's ruler as
  she passes. "Good morning," she says. "You'll want to note that the candles held." Then she goes
  inside.
- *Watched:* Her window in the east tower's still lit. It's been lit all night, without anybody's
  Roll in it. And just as the sun gets over the orchard wall, that exact moment, it goes out. Like
  somebody was waiting up there for the same thing we were.
- *Fallback:* Her window in the east tower's lit, in broad daylight, and nobody can say for how
  long.

Nobody asks. Penny opens her mouth to, and Gwendolyn puts a hand on her arm, and Penny shuts it
again and writes something on a fresh card instead. She doesn't show me what.

I don't know if the Headmistress was keeping the Hunt off us all night, or keeping it company. I
don't know a lot of things this morning. I know the sun came up.

### Node `the-margin` *(insertion: Keep Watch)*

Boggle's got the Roll open on the courtyard wall, in the cold, with her pencil. She's writing in
the margin. Everything that sat up on the longest night goes in the margin. That's the custom. She
says so. I've never heard of it, which means she might have just made it up, which is how customs
start.

*Every candle in the west row. The third stair. The slow clock. Ambrose's knees.*

{insert:keep-watch}

- *With:* And then she holds out the pencil to you, and you tell her what you told me, what kept
  watch with you at home, and she writes it in, small, in the margin of the green book: “{sentence}”
  "Two watches," she says. "Ours and yours. The dark had its hands full."
- *Without:* And then, at the bottom, she writes *The Book*, and underlines it. "It was in your
  house all night," she says to you. "Whether you sat up or not. It kept watch for you. That's what
  the other one's for." I didn't know that's what I was doing. I think I was.

### Node `twelve`

"It's not over," Gwendolyn says, on the way in. She's got frost on her knees. "In some places it's
just started. The twelve nights. When the Hunt's out. Last night was the first. In Germany they
say you mustn't hang your washing out between now and the New Year, or the Hunt gets tangled in it
and takes it away." She looks at the sky, which is pale and clean and empty. "And things talk. At
midwinter. That's the other thing they say."

"Things?" says Penny.

"Animals in the stable, at midnight on Christmas Eve. That's the famous one." Gwendolyn shrugs.
"I've never seen why it'd stop at animals."

Neither have I.

In the Kitchens there's a new riddle on the menu board. Same cold hand. Under *Porridge*.

*The more of me you make, the more you leave behind.*

Penny looks at it, and looks at the ruler in her hand, and says, "Footprints," and Ambrose says,
"Don't you dare rub it off."

Penny turns her card over and starts a new count under the old one. *Twelve nights: 1.*

**Cast memories:**
- `gwendolyn-mythwright` · `december.frost.prints` · Gwendolyn measured the Huntsman's hoofprints
  in the frost. *Aside:* "The frost doesn't lie. It doesn't explain itself either."
- `penny-blackletter` · `december.frost.thorne` · Penny saw something of the Headmistress at dawn
  after the Long Watch, and didn't ask. *Aside:* "I wrote it on a fresh card. I'm not filing it
  yet."
- *Gossip:* "{teller} says there were hoofprints in the frost right up to the Great Hall window,
  and something about the Headmistress at sunrise nobody'll explain."

*Braid:* In the morning after the Long Watch there were hoofprints in the frost right up to my
reader's window, and a new riddle in cold chalk on the menu board: the more of me you make, the
more you leave behind.

---

## Interlude C. Porridge Twice

**id** `december.interlude.porridge-twice` · **When** Tue Dec 22 to Wed Dec 23 · **Room** the
Kitchens · **Depends on** scene 9 · **Cast** Ambrose Trencher, Dr. Vellum, everybody

**Opening:** After the Long Watch, Ambrose made porridge for everybody twice.

The Kitchens are full of people who haven't slept, which is a particular kind of quiet. Everybody's
too tired to talk and too awake to stop.

Ambrose makes porridge. Then he makes it again. Not because anybody's asked for seconds. Because the
first lot went into people and the second lot's for the bit of them that's still up on the west
sill.

Dr. Vellum sits at the end of the long table with a notebook, writing down what it cost. *Headache
(Wicker). Short temper (Pippa). A first-year crying over porridge.*

Then, under that, smaller: *Everybody here.*

Vellum looks at it for a while. Then closes the notebook and has a second bowl.

*Braid:* After the Long Watch Ambrose made porridge for everybody twice, and Vellum wrote down what
the night had cost, and then wrote down everybody's name under it.

---
## 10. The Twelve Nights

**id** `december.scene.twelve-nights.<n>` for n = 2 to 11 · **When** one each evening, Dec 22 to
Dec 31 · **Room** the Kitchens' board, then the Reader's own house · **Cast** the Book, Penny, the
Cast member who answers the chalk, and one Neighbour a night
**Recalls** the ending (night eleven only) · **Needs** (with the app update) the Reader's
Neighbours by name, via `{{neighbour}}`; ships on the fallback list
**Night one** is the Long Watch (scene 8). **Night twelve** is the residue (R).

Each leaf has three short parts, always in this order, so a Reader who dips in on any night knows
where they are:

1. **The board.** Yesterday's chalk riddle and who got it. Then this morning's, in the same cold
   hand. (The Huntsman's writing from the road. Nobody ever says so. Everybody knows.)
2. **The house.** One line of what the Academy's doing tonight.
3. **The ask.** One Neighbour, or one thing every house has, and the same small ask every night.

**The ask, every night:** Go to it tonight. Sit with it a minute. Let it say something. If it knows
the answer to the chalk, it can say that instead. *One sentence: what did it say?*

**How the leaves come and go.** Each night's leaf arrives at dusk and stays until the next one
comes. A leaf nobody answers leaves quietly when the next arrives. It isn't saved up, counted, or
mentioned again. Penny's card counts the Academy's nights.

**With Neighbours** (app update): the leaf takes one living Neighbour by name, least recently seen
first, never one that's resting or gone, and its first line uses the name and the Book's one fact
line about it (`Neighbours.line(for:)`): *"Night four. Gerald hasn't been in your Pages since
November. Go and stand under him tonight. Let him say something."* The fallback thing's line stands
in when the Reader has no living Neighbour left unasked.

| Night | Date | Yesterday's chalk, answered | This morning's chalk | The house tonight | Fallback thing, and the Book's line |
|---|---|---|---|---|---|
| 2 | Tue Dec 22 | *What goes over every house and stops at one?* "Him," says Penny, and nobody argues. | *The more of me you make, the more you leave behind.* | Everybody's in bed by eight, even Ambrose. The candles are out except one. | **The front step.** Everybody who came to your house this year stood on it. Ask it who was the best. Then ask it who was the worst. |
| 3 | Wed Dec 23 | Footprints. Penny got it before breakfast. She had a ruler. | *I've got a face and two hands and I've never once clapped.* | Gwendolyn's taken the washing in off the line. All of it. "Just in case." | **The clock.** It's been counting the long nights the same as Penny. It must have an opinion about them. |
| 4 | Thu Dec 24 | A clock. Penny again, about the Stacks clock. "Eleven minutes slow. Still counts." | *You can hold me without touching me, and I only show when it's cold.* | Gwendolyn's going down to the stable at midnight with a lantern, to see if the animals kneel. | **The window.** It's the night things are meant to talk. Your window's watched every night this month. Breathe on it and ask it what it saw. |
| 5 | Fri Dec 25 | Your breath. Gwendolyn, from the stable, at one in the morning, with steam coming out of her. | *The longer I stand up, the shorter I get.* | The long table's laid end to end for anybody who's here. Ambrose has set places for some who aren't. | **The kettle.** It's been trying to say something for years. It only ever gets as far as the whistle. Put it on and wait. |
| 6 | Sat Dec 26 | A candle. Ambrose, without looking up from the gravy. | *I go up and down the whole house all night and I never move.* | Wicker's running the forfeits in the Great Hall. Nobody's safe. | **The stairs.** They've carried you up and down for years and nobody ever asked them anything. Sit on the third one. |
| 7 | Sun Dec 27 | The stairs. The first-year who answered for the third stair. She's very proud. | *The more I dry, the wetter I get.* | Boggle's doing the chimneys. She talks to each one before she sweeps it. | **The coat on the hook.** It's been out in every weather you have. It's seen more of the dark this month than you have. Ask it what's out there. |
| 8 | Mon Dec 28 | A towel. Ambrose, with one over his shoulder, very pleased. | *I'll answer anybody, in any language, and nobody's ever once asked me a question.* | Ambrose has said there'll be a wassail on New Year's Eve. He's counting cups. | **The oldest book you own.** I'm asking this one for me. It's older than me, probably. I want to know what it thinks of me. Don't tell me if it's rude. |
| 9 | Tue Dec 29 | An echo. Gwendolyn, from the roofs, shouting it, and the roofs shouting it back. | *Say my name and I'm gone.* | Penny's started a card for next winter already. It just says *Next winter* and a lot of space. | **The bed.** It knows how you sleep. It's never told anybody. Ask it if it'll tell you. |
| 10 | Wed Dec 30 | Silence. Nobody said it. Pippa wrote it on the board under the riddle, in very small letters. | *I go all the way to the sea and I never move.* | Serenity's drawing a road onto her map, out of the made-up realm, that goes all the way to the edge of the paper and off it. | **The door you use most.** It's opened for you more than anybody has. Ask it where you've been. |
| 11 | Thu Dec 31 | A road. Serenity, before anybody else, without looking up from the map. | *You can keep me after you've given me away.* | Tonight's the wassail. Bring a cup. | **The mirror.** Last night of the year. It's seen every one of your faces this year. Ask it which it liked best. |

*Night two's chalk is the one from the sixteenth, answered at last. Night three's answer is
already on the morning card in Frost; the leaf says it again for a Reader who missed Frost. Night
eleven's riddle (a promise, your word) is answered at the wassail, by Ambrose, at the tree. The
answer to night twelve's is the month.*

**Night eleven, the ending line.** On Dec 31 the board line takes the ending recall: *Riddled:* the
chalk's slanting more than usual, like it was written laughing. *Named:* there's a little mark under
the riddle Pippa says is a bow. *Watched:* the chalk's warm. *Fallback:* nothing.

*(Every fallback thing is a real, literal object. Night ten's is a literal door: allowed.)*

**Cast memories** (on the leaf, not the ask, so a Reader who only reads still keeps them): one per
Cast answerer, e.g. `penny-blackletter` · `december.chalk.footprints` · *Aside:* "Footprints. I had
a ruler. It wasn't hard." `serenity-brown` · `december.chalk.road` · *Aside:* "A road. I've been
drawing one for days. Of course I got it."

**Braid (per night, when the Reader answers):** On the {n}th of the Twelve Nights my reader went
and sat with {the thing} and let it say something.

---

## Interlude D. The Washing

**id** `december.interlude.the-washing` · **When** Wed Dec 23 to Sun Dec 27 · **Room** the yard ·
**Depends on** the second night's leaf · **Cast** Gwendolyn Mythwright, Ambrose Trencher, Wicker
Eddies

**Opening:** Nobody's hung any washing out since the solstice. Not one sock.

The line in the yard's empty. It's been empty for three days. In the laundry there are towels over
every radiator and shirts on the backs of chairs and Ambrose's aprons hung up along the dresser like
flags.

"It's folklore," Gwendolyn says. "It's only folklore."

She's the one who took it all in.

Wicker hangs one sock on the line. Just one. To see.

In the morning the sock's gone. The peg's still there. Nobody saw anything.

"Fox," says Ambrose.

"Fox," says Gwendolyn, and writes it down, and then writes it down again under a different heading.

Wicker doesn't hang out the other sock. He wears it on its own for the rest of the week, on his
left foot, and won't explain.

*Braid:* Nobody at the Academy hung out washing in the Twelve Nights, except Wicker, who hung out
one sock to see, and it went.

---

## 11. Midnight in the Stable

**id** `december.scene.midnight-stable` · **When** Thu Dec 24, midnight · **Room** the stable ·
**Cast** Gwendolyn Mythwright, Damien Nights, the cart horse, the stable cat, the Book
**Pinned:** floor on Dec 24.

**Opening:** At midnight on Christmas Eve the animals are supposed to kneel. Gwendolyn's going to
check.

### Node `entry`

The stable's warmer than you'd think. It smells of hay and horse and the paraffin in Gwendolyn's
lantern, and the cold's outside the door like a dog that hasn't been let in.

There's the Academy's one cart horse, who's called Bramble and is older than most of the faculty.
There's the stable cat, who isn't called anything because she won't come when she's called, so
what's the point. And there's Gwendolyn on an upturned bucket with her notebook, and you, and me.

"There's an old belief," she whispers. "All over Europe. That at midnight on Christmas Eve, the
animals in the stable kneel. Or they talk. In some places they talk. A man called Thomas Hardy
wrote a poem about it, about wanting to go and see, and not quite believing, and wanting to anyway.
That's me. That's exactly me."

"You don't believe it," I'd say, if I could.

"I don't believe it," says Gwendolyn. "I'm going to sit up and watch anyway. A wonder with evidence
behind it is a wonder you don't have to be lonely about. So I'm getting the evidence."

The stable door creaks and Damien Nights comes in and sits down on a hay bale without asking. He
doesn't say anything. He looks at the horse.

The clock on the Kitchens' tower starts striking.

### Node `midnight`

On the eleventh stroke Bramble lies down.

Slowly. Front legs first, folding, like an old man getting down onto a garden kneeler. Then the
rest of him, with a long sigh, into the straw.

Gwendolyn's pencil stops.

The cat looks at all of us, one at a time, as if she's counting, and walks out under the door.

"He lay down," Gwendolyn says. "Horses lie down at night. That's what horses do."

"He knelt," says Damien.

It's the first thing he's said. He doesn't say anything else. He doesn't need to.

Gwendolyn looks at the horse for a long time, and then at her notebook. Then she writes. I can see
it, upside down, by the lantern.

*Midnight, Christmas Eve. Bramble lay down. (G.M.) Bramble knelt. (D.N., witness.) Filed under
both.*

"Nobody's lonely," she says, to the horse, and blows the lantern out.

For a Reader who keeps Christmas this is the Christmas Eve leaf. For everybody else it's a stable
at midnight in the middle of winter, and that's enough.

**Cast memories:**
- `gwendolyn-mythwright` · `december.stable.both` · On Christmas Eve Gwendolyn sat up in the stable
  to see if the animals knelt at midnight. *Aside:* "Lay down. Knelt. Filed under both, with a
  witness."
- `damien-nights` · `december.stable.knelt` · Damien said the cart horse knelt at midnight on
  Christmas Eve. *Aside:* "It knelt. I saw it. I don't care what the notebook says."
- *Gossip:* "{teller} says Bramble knelt at midnight on Christmas Eve. Or lay down. Depends who you
  ask. Gwendolyn's filed it under both."

*Braid:* At midnight on Christmas Eve the cart horse lay down in the straw, or knelt, and Gwendolyn
filed it under both.

---

## 12. Forfeits

**id** `december.scene.forfeits` · **When** Sat Dec 26 · **Room** the Great Hall · **Cast** Wicker
Eddies, Pippa Pilcrow, Professor Mook, Ambrose Trencher, the Book

**Opening:** The Great Hall's playing forfeits. You lose, you do what they say.

### Node `entry`

Nobody can move. Everybody ate too much yesterday and nobody's slept properly since the solstice,
and the Great Hall's full of people lying on benches in paper crowns making small noises.

Wicker stands on a table and bangs a spoon on a saucepan lid.

"Forfeits," he says.

Everybody groans. Everybody sits up.

It's an old game, older than the Academy. You play something, blind man's buff, the minister's cat,
anything, and whoever loses pays a forfeit, and the forfeit's whatever the winner says. Back before
there was anything else to do in winter, people played it for whole evenings. I've got rules for it
in three different books and they all disagree.

Wicker's rules are simple. He's running it. He's terribly fair. That's the only way forfeits work.

### Node `the-forfeits`

Professor Mook loses at the minister's cat and has to say a word he disapproves of, in its new
meaning, in a sentence. He stands up. He straightens his waistcoat.

"That pudding," he says, "was, I am told, *literally* the best I have ever eaten." He sits down. "It
was not. It was figuratively the best."

The Hall cheers like he's won something.

Pippa has to talk for an hour using only full stops. No commas. No question marks. She nearly dies
of it.

"Pass. The. Salt."

"Ask nicely," says Wicker.

Pippa looks at him with her whole soul. "Please. Pass. The. Salt."

Ambrose's forfeit is to sit down and let somebody else bring him a plate.

He can't do it. He sits down. He gets up again to fetch a spoon. Wicker points at the chair. He sits
down. He gets up because he's seen a pan boiling over through two walls. He sits down a third time
and holds onto the bench with both hands and a first-year brings him a plate of leftover pie, and he
looks at it like it's a letter from a long-lost relative.

"Thank you," he says, very hoarse.

Wicker never pays his own. Every time he loses, he says, "Saving it," and writes it in a ledger. By
the end of the night he's got nine forfeits saved up. Nobody can work out what he's planning.

**Cast memories:**
- `wicker-eddies` · `december.forfeits.fair` · Wicker ran the forfeits in the Great Hall after
  Christmas and saved up nine of his own. *Aside:* "Terribly fair. That's the only way forfeits work.
  Nine saved. Watch this space."
- `ambrose-trencher` · `december.forfeits.plate` · Ambrose's forfeit was to sit down and be brought
  a plate. *Aside:* "Sat down. Got up. Sat down. Somebody else brought the plate. I'll never
  recover."
- `pippa-pilcrow` · `december.forfeits.full-stops` · Pippa had to talk for an hour in full stops.
  *Aside:* "Never. Again."
- *Gossip:* "{teller} says Trencher had to sit down and be brought a plate and it took him three
  goes."

*Braid:* After Christmas the Great Hall played forfeits, and Ambrose had to sit down and let somebody
bring him a plate, and it took him three goes.

### Crossing *Pay a Forfeit*

**id** `december.mission.pay-a-forfeit` · **Open** Dec 26 to 31 · **Quoted in** Wassail (scene 13)

**Opening:**

Wicker's ledger has a column with your name at the top.

Here's the forfeit. Let somebody you live with, or somebody you love, pick one small daft thing for
you to do. Not cruel. Daft. Sing to the soup. Talk in full stops. Wear one sock. Then do it, all the
way, without arguing. That's the rule. The forfeit's whatever the winner says.

Then tell me what you had to do. Wicker will want it for the ledger.

**Invitation:** Let somebody pick one small daft thing for you to do, and do it.
**Return prompt:** What did you have to do?
**Kept response:** Paid in full. Wicker's put a line through it in the ledger, and drawn a little
crown next to it, which he doesn't do for everybody.
**Braid:** My reader paid a forfeit: they let somebody pick one small daft thing for them to do, and
did it.
**Cast memory (on the return only):** `wicker-eddies` · `december.forfeits.reader-paid` · The reader
paid a forfeit of their own. *Aside:* "Paid in full. Little crown. You earned the crown."

---

## 13. Wassail

**id** `december.scene.wassail` · **When** Thu Dec 31, New Year's Eve, after dark · **Room** the
orchard · **Cast** Ambrose Trencher, Lydia Boggle, Min-seo Kim, Wicker Eddies, the Book
**Recalls** the ending · **Insertion** *Pay a Forfeit* · **Pinned:** floor on Dec 31.

**Opening:** The orchard's oldest apple tree is owed a song. Bring a cup.

### Node `entry`

There's an old apple tree at the bottom of the orchard that nobody planted. It's bent nearly
double, like it's looking for something it dropped, and it's got mistletoe up in its branches in
round green balls like it's wearing its own decorations.

Tonight the whole Academy's standing round it in the dark with lanterns and cups.

Ambrose has a great wooden bowl of hot spiced apple, steaming, with slices of toast floating on
top. He's very serious about the toast.

"Wassail," he says. It's an old word. It means *be well*. "In the cider counties they do it on
Twelfth Night. We do it tonight, because it's the last night of the year and the trees should
know where they stand."

Min-seo goes up to the tree first. She asks its permission before she touches it. She always does,
with plants. Then she takes a piece of toast out of the bowl and puts it up in the fork of the
branches.

"For the robins," she says. "That's the tree's share."

Then Ambrose pours a cup of the hot apple onto the roots, slowly, all the way round.

### Node `the-ledger` *(insertion: Pay a Forfeit)*

"Before the noise," says Wicker. "Debts."

He's got his ledger. He reads it out by lantern light, everybody's forfeits, paid and unpaid. Mook's
*literally*. Pippa's full stops. Ambrose's plate. Then your name.

{insert:pay-a-forfeit}

- *With:* He reads out what you had to do. Your forfeit, from your own house, in front of the whole
  orchard: “{sentence}” "Paid in full," says Wicker, and the whole orchard cheers, and somebody
  bangs a saucepan too early and gets told off.
- *Without:* "Owed," Wicker reads. "One forfeit. Any time. No interest." He closes the ledger.
  "Forfeits keep," he says. "That's the beauty of them."

Then he reads his own nine, all at once, and pays them all at once, which turns out to be what he was
planning. He sings to the tree. He talks in full stops. He wears a saucepan. He does a handstand
against the orchard wall and holds it for a count of ten while Pippa counts very slowly. It takes a
while. It's the best thing I've ever seen.

### Node `the-noise`

And then everybody makes as much noise as they can.

Pots and pans. Wicker's got two saucepan lids and no shame. Somebody's got a whistle. Boggle bangs
her keys together. The noise goes up into the dark, over the orchard wall, out to wherever the Hunt
is tonight, and the old stories say that's the point: you make a racket to send off whatever's in
the dark, so the tree can sleep safe till spring.

And far off, very high, the Hunt goes over. For the last time this winter. You can hear the hounds,
a long way away, going north.

{the-last-pass}

**Recall** `{the-last-pass}` (the ending):
- *Riddled:* And under the hounds, faint, a long way off, there's a laugh. Like ice cracking on a
  pond. Boggle stops banging her keys. Then she starts again, louder.
- *Named:* And the hounds are calling a name. For once they're calling a name, long and thin, over
  and over, like somebody's been taught it and won't stop saying it. I can't make out what it is.
  You can. I know you can. I'm not going to ask.
- *Watched:* And out on the road beyond the orchard, very far off, there's one small light. Like a
  lantern somebody's holding up. It doesn't move. It's there for as long as the noise goes on, and
  when the noise stops, it goes out. Like an answer to a window.
- *Fallback:* And then it's gone, north, away, and the orchard's just an orchard again.

Under the tree, in the frost, there's the last of the hoofprints. *(Named only.)* The shallow one.
Min-seo's put a ring of stones round it. Nobody asked her to.

### Node `the-deal`

When it's quiet again Ambrose stands in front of the tree with the empty bowl.

"Here's how it goes," he says, to you, because you're nearest. "It's a deal. We look after you. We
keep the frost off your roots and the goats off your bark. You give us apples. Everybody says their
bit of it out loud, so the tree's heard it."

He says his bit. It's about pies. It's quite long.

Then he says, "And here's the answer to this morning's, while I'm at it. *You can keep me after
you've given me away.* Your word. A promise. That's what this is. That's all a wassail ever was."

Then everybody looks at you.

**Prompt:** What do you promise the tree?

- **Choice `promise` — “Make your promise.”**
  *Result:* You say your bit, out loud, so the tree's heard it.

  The tree doesn't say anything. Trees don't, at the time. They say it in September.
  *Braid:* On the last night of the year the Academy wassailed the oldest apple tree, and my reader
  made it a promise out loud, so it heard.
  *Tags:* `december:wassail-promised`

**Cast memories:**
- `ambrose-trencher` · `december.wassail.pies` · On the last night of the year Ambrose wassailed the
  oldest apple tree and promised it pies. *Aside:* "It was a reasonable promise. The tree knows
  what it's getting."
- `min-seo-kim` · `december.wassail.robins` · Min-seo put the toast up in the tree's branches for the
  robins. *Aside:* "The tree's share. You always leave the tree's share."
- `wicker-eddies` · `december.wassail.nine` · Wicker paid all nine of his saved forfeits at once at
  the wassail. *Aside:* "Nine at once. That was the plan. It was always the plan."
- *Gossip:* "{teller} says the whole Academy banged saucepans at an apple tree on New Year's Eve.
  Wicker brought lids. Wicker also did a handstand."

### Crossing *A Deal with a Tree*

**id** `december.mission.deal-with-a-tree` · **Open** Dec 28 to 31 · **Standing deal** (app update)
called in at a week, a month, at blossom and at a year

**Opening:**

Ambrose says there'll be a wassail on New Year's Eve. The whole Academy, and the oldest tree in the
orchard, and a great deal of noise.

You can do one too. Before the year's out, go to a tree. A real one. Your own if you've got one. The
one in the park you always pass. The one outside the window you lit.

Toast it with whatever's in your cup. Tea's fine. Water's fine. Say a promise to it out loud, what
you'll do for it, and ask for something back. That's a wassail. It's a deal, and it's a very old
one. We look after you. You give us something.

Then tell me the deal.

And I'll come back for it. That's what a deal's for. In a week, and in a month, and when it blossoms,
and in a year, I'll ask you how it's going.

**Invitation:** Before the year's out, go to a tree. Toast it. Make it a promise out loud, and ask
for something back.
**Return prompt:** The deal.
**Kept response:** That's a deal. I've written it down where I keep the others. I'll be back for it.
So will the tree, in its way.
**Braid:** Before the year was out my reader went to a tree, toasted it, and made it a deal out loud.
**Cast memory (on the return only):** `ambrose-trencher` · `december.wassail.reader-deal` · The
reader wassailed a tree of their own. *Aside:* "Your own tree. Good. Keep your end. They always keep
theirs."
*(Without the app update, cut the last paragraph of the opening, so the Book doesn't promise what it
can't do yet. If the Reader didn't answer by the 31st, the residue says Ambrose poured a cup on the
old tree's roots in their name, and the tree's still owed a visit.)*

---

## R. The Last of the Twelve

**id** `december.scene.last-of-the-twelve` · **When** Fri Jan 1 (residue), night twelve · **Room**
the Kitchens, then the Reader's Roll · **Cast** Ambrose Trencher, Penny Blackletter, Lydia Boggle,
the Book
**Recalls** the ending, scene 4's Roll choice · **Insertion** *A Name Out Loud*

**Opening:** The last of the Twelve Nights. There's one more riddle on the board.

### Node `the-board`

It's the first day of the year and the Kitchens are very quiet. Everybody's asleep except Ambrose,
who doesn't, and Penny, who's taking her card down off the door.

*Nights kept: 26. Twelve nights: 12. Candles: all of them held.*

She files it under December.

There's one more riddle on the menu board. The last one. Same cold hand.

*It's yours, but other people use it more than you do.*

Nobody has to think about it. Penny says it. Ambrose says it. I say it, inside, where nobody can
hear.

Your name.

{the-signature}

**Recall** `{the-signature}` (the ending):
- *Riddled:* And under it, in the same hand, smaller, the answer to yours: *Everybody. By name.*
- *Named:* And under it, it's signed. With a name. The one you gave him. I can see it from here. I'm
  still not going to write it down. You know what it says. That's enough. That's the safest it'll
  ever be.
- *Watched:* It isn't signed. But the chalk's warm. You touch it, and it's warm, like somebody was
  standing right here a minute ago with their hands round a mug.
- *Fallback:* It isn't signed. It doesn't need to be.

Ambrose looks at it for a long time. Then he gets the cloth, and for the first time this winter he
rubs a riddle off the board. Slowly. All of it.

"That one's answered," he says.

### Node `your-roll` *(insertion: A Name Out Loud)*

Boggle closes the green Roll and puts it away till next winter. The last line in it, at the bottom,
is whatever the missing one became. The pots. Brass. An o in pencil. Me.

Then it's your Roll's turn. I said I'd read it out on the last of the long nights. This is the last.

{insert:name-out-loud}

- *With:* So I read it. Out loud, in your house, the way you said the name in the first place.
  “{sentence}” Here. *(With Neighbours, the Book then reads each living Neighbour's name, and each
  gets a "Here.")*
- *Without:* Your card's still mostly empty, and that's allowed. A blank Roll's just a house that
  hasn't been introduced yet. So I read your house anyway. The kettle. The coat on the hook. The
  stairs. The window. Here, all of them. They don't know they've got names yet. They will.

{who-reads-it}

**Recall** `{who-reads-it}` (scene 4's choice, by carry-forward):
- *on-it:* And then the top of the card, where you wrote me. I read myself out. It's very odd. Here.
- *keeper:* I'm the keeper. The keeper isn't on it. I read the last name, and I close the card, and
  I keep it in my back cover, and that's my job, and I like it.
- *leave:* I'm not on it. I'm the one that goes out on the road with you. I read it all the way to
  the end, and then I read you.
- *Fallback:* And then you. I read you last. Here.

### Node `the-chair`

Ambrose takes the second chair back down to its corner by the dresser.

Then he stands and looks at it.

Then he brings it back out again and leaves it by the range, facing the window.

"It's still dark at four," he says. "Somebody'll have to sit up with that."

He looks at you when he says it.

**Cast memories:**
- `penny-blackletter` · `december.residue.card` · On the first of January Penny took the nights card
  off the Kitchen door and filed it under December. *Aside:* "Twenty-six nights. Twelve of the
  twelve. All candles held. I filed the card. I didn't file the feeling."
- `ambrose-trencher` · `december.residue.last-chalk` · On the first of January Ambrose rubbed the
  last chalk riddle off the board, because it was answered. *Aside:* "Your name. Took him all winter
  to ask it. Took us one breath to answer."
- `lydia-boggle` · `december.residue.roll-away` · Boggle put the Roll of the House away till next
  winter. *Aside:* "It's away. It's not finished. A Roll's never finished. Somebody always moves
  in."
- *Gossip:* "{teller} says the last riddle on Trencher's board was the easiest one of the winter, and
  he rubbed it off himself."

*Braid:* On the last of the Twelve Nights there was one more riddle on the board, and everybody knew
the answer. Then I read out my reader's Roll, and every name on it got a "Here".

**Hand-off to January and February:** the hunt outcome memory, the missing-one tag, the Roll choice
tag, and whether the Reader's deal with a tree is standing.

---

## What these need from the conversion

- **Insertions** (`findingInsertion`, runtime 5), one per node, each with its fallback written
  above: *Listen Up* → Frost `the-file`; *A Light in the Window* → Long Watch `the-row`; *Bring a
  Riddle* → Long Watch `riddles`; *Keep Watch* → Frost `the-margin`; *Pay a Forfeit* → Wassail
  `the-ledger`; *A Name Out Loud* → residue `your-roll`. An insertion's source crossing must be in
  the same issue and run. The *A Name Out Loud* insertion is read in residue: check the resolver
  renders residue nodes with same-run insertions.
- **Crossing Cast memories** sit on the crossing scene itself (`scene.castMemories`), so they freeze
  only when the return is answered (`completed`), never on the invitation's Keep.
- **Recalls** on Ambrose's `the-guest.bowl.*` memories (scenes 3, 8), the `december-watch-*` tags
  (scenes 3, 5, 8), November's name tags (scene 1), and this month's ending memories on
  `lydia-boggle` (`december.watch.riddled` / `-named` / `-watched`) in scenes 9, 10 (night eleven),
  13 and R. Every one with a fallback.
- **Carry-forward** (runtime 5) from scene 3's `what-to-do` choice into the Long Watch
  `the-hours`, and from scene 4's `me` choice into the residue `your-roll`. Scene 8 combines a
  recall (November) with a carry-forward (scene 3) in one node. If one node can't take both, split
  `the-hours` into `the-hours` (recall) and `the-missing-one` (carry-forward with four recall
  variants per choice).
- **Per-variant choice results** in scene 3: one choice label, four result texts. If the scene
  format can't carry that, split scene 3 into four scenes gated on the recall, with the fallback as
  the default.
- **Twelve Nights leaves**: ten crossings, one per evening Dec 22 to 31, each live from that date
  until the next leaf's date, return the same window. Unanswered ones close without a trace. Their
  Cast memories sit on the leaf's node, not the return.
- **The Neighbours placeholder** for scene 4 and the Twelve Nights (app update), with the fallback
  lists above. *A Name Out Loud* tagged as a naming working.
- **The wassail deal** on the Phase 3 standing-deal engine, or its last opening paragraph cut.
- **Pinned beats need floors:** scenes 1 (Dec 3), 5 (Dec 13), 8 (Dec 21), 9 (Dec 22), 11 (Dec 24),
  13 (Dec 31), each Twelve Nights leaf, and R (Jan 1).
- **Penny's card** as a Bleed desk piece and margin token, by date: Dec 6 *0*, Dec 9 *3*, Dec 13
  *7*, Dec 16 *10*, Dec 20 *14*, Dec 21 *15 (tonight: the long one)*, then *Twelve nights: n* under
  it, and Jan 1 *Nights kept: 26. Twelve nights: 12. Candles: all of them held.*
- **The chalk board** as a Bleed desk piece too: the morning's riddle, Dec 17 to Jan 1.
- **Outcomes** recorded for January and February: `december:hunt-riddled` / `-named` / `-watched`,
  `december:missing-called` / `-written` / `-sit-up`, and `december:book-on-roll` /
  `-keeps-roll` / `-on-the-road`.
- **The edition.** December's monthly prints *The Twelve Nights* as one leaf: each night's thing and
  what it said, in the Reader's words, for the nights they answered, and nothing for the nights they
  didn't. *Who Lives Here* already prints the Neighbours.
- **Voice pass** before conversion: written to the rules (no semicolons or dashes in reader prose,
  no "the Book" in narration, no hands, no hinge), but not yet through the Prose Audit or
  `BookCharacterLint`.
