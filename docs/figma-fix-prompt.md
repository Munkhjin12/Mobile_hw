You are a senior product designer. Update the existing Figma file for ShatarPlus, a Mongolian-language mobile chess app (Flutter) inspired by chess.com's layout. Do not create a new file.

Figma file: https://www.figma.com/design/UaBhsfALFSRSeT2WM3qhCp/ShatarPlus?node-id=2-7
Code (source of truth for the design): this repository, especially `lib/main.dart`, `lib/ui/*.dart`, `lib/mn.dart` (all UI text) and `docs/requirements.md`.

## Rules
- Keep the current visual style, frame size 390×844 and frame naming like "Нүүр · Гэрэлтэй" ("Section · Variant").
- Every UI string must be Mongolian, copied exactly from `lib/mn.dart`. Do not invent English text.
- Use Auto Layout and components. Do not make detached one-off shapes.
- Use these design tokens (taken from `lib/ui/common.dart` and `lib/ui/board.dart`). Create them as Figma color styles or variables:
  - forest `#254F3A` (primary), lime `#D1E8AA` (accent button), cream `#F7F6EF` (light background), dark surface `#141E19`
  - Board light squares `#EAE2C7`, dark squares `#829973`, last-move highlights `#DCE3A5` and `#A8B86E`, selected/hint `#E8C76E`
  - Headings: Noto Serif Bold. Body text: the system sans font. Minimum text size 12pt. Minimum tap target 48×48.
- Do not delete existing frames. Fix them in place.

## Task 1. Fix outdated frames to match the current app
1. **"Plus · Өдрийн хязгаар"**: rename the frame to "Premium · Багц". Remove "ShatarPlus Plus", "Демо эрх · Төлбөргүй" and "Plus идэвхжүүлэх". Build instead:
   - The heading "ShatarPlus Premium"
   - Two plan cards. The "Үнэгүй" card lists the items of `Mn.freeFeatures`. The "ShatarPlus Premium" card is highlighted (primaryContainer) and lists the items of `Mn.premiumFeatures`.
   - The help text `Mn.paymentHelp`, a "Гүйлгээний дугаар" text field and the primary button "Premium хүсэлт илгээх"
2. **Профайл**: replace the "Үнэгүй" tile with a "ShatarPlus Premium" tile whose subtitle is "Хязгааргүй бодлого, шинжилгээ · Админ баталгаажуулна". For admins, the "Удирдлага" tile subtitle is "Premium хүсэлтүүд · Бодлого нэмэх".
3. **Нүүр (light and dark)**: the hero card becomes "Онлайн өрөг" with the text "Хугацаагаа сонгоод ойролцоо рейтингтэй өрсөлдөгч олно." and the lime button "Өрсөлдөгч хайх". Below it come the tiles "Компьютертэй тоглох" and "Найзтайгаа тоглох", then the heading "Дасгал ба хичээл" with the tiles "Шатрын бодлого" and "Гарааны урхи". For the guest variant, add the text `Mn.guestHelp` above the tiles.
4. **Тоглох**: 3 tiles: Онлайн тоглох (3, 5, 10 минут · Рейтингтэй), Компьютертэй тоглох (5 түвшин · Рейтинггүй), Найзтайгаа тоглох (Нэг төхөөрөмж дээр 2 тоглогч · Бүртгэлгүй). Then the "Дасгал ба хичээл" section.
5. **Puzzle · Нүүдэл олох**: replace "Үлдсэн эрх 2" with "Өнөөдөр үлдсэн: 4". On the start state, show "Үнэгүй: өдөрт 5 бодлого, 1 шинжилгээ."
6. **Удирдлага**: at the top, add the "Premium хүсэлтүүд" section. Each request card shows the user name · email, "Гүйлгээний дугаар: …", the date, and the buttons "Батлах" (filled) and "Татгалзах" (outlined). The "Бодлого нэмэх" form stays below it.

## Task 2. Add the missing frames
7. "Найзтайгаа тоглох · Өрөг": the app bar has the title and a flip icon button. Top PlayerStrip "Хар", board, bottom PlayerStrip "Цагаан" with status "Цагааны нүүдэл". Then a switch "Ээлж бүрт хөлгийг эргүүлэх", the buttons Буцаах / Бууж өгөх / Шинэ өрөг, and the move history.
8. "Гарааны урхи · Жагсаалт" and "Гарааны урхи · Хичээл". Use the lesson list from `lib/ui/openings.dart` and `lib/i18n/openings_mn.dart`. The lesson screen has a segmented control "Урхи тавих" / "Хамгаалах", the step counter "Алхам 2/5", the board with a hint square highlighted, the buttons "Санамж" / "Нүүдлийг харах" / "Буцаах" and the link "Бичлэгээс үзэх".
9. "Premium · Хүлээгдэж буй", "Premium · Татгалзсан", "Premium · Идэвхтэй": state variants of frame 1, using `Mn.paymentPending`/`Mn.pendingHelp`, `Mn.rejectedHelp`, and "Premium идэвхтэй" + "Ашиглах сүүлийн өдөр 2027.01.10".
10. "Удирдлага · Хугацаа сонгох": the date picker dialog titled "Premium дуусах өдрийг сонгох".
11. "Өдрийн хязгаар · Dialog": the title "Өнөөдрийн үнэгүй эрх дууслаа", the text `Mn.limitHelp`, and the buttons "Хаах" / "ShatarPlus Premium".
12. "Нэвтрэх" (email, password, "Нууц үгээ мартсан уу?") and "Нууц үг сэргээх" (email field, "Сэргээх холбоос авах", success text `Mn.recoverySent`).
13. "Онлайн · Хайж байна": a spinner, "Ойролцоо рейтингтэй өрсөлдөгч хайж байна…" and the outlined button "Хайлтыг зогсоох".
14. One example each of the loading, error ("Мэдээллийг авч чадсангүй." + "Дахин оролдох") and empty ("Дууссан өрөг алга.") states.

## Task 3. Make the game screens closer to chess.com
15. Build a **PlayerStrip** component: avatar circle, name, rating in parentheses (for example "Саруул (1216)"), captured pieces, and a clock box on the right. The side to move gets the forest clock background. Variants: active/inactive, white/black, with/without clock. Use it in every game frame (Офлайн, Онлайн, Найзтайгаа).
16. Make the board full width (390px, no side margins) in all game frames.
17. Add a horizontally scrolling move list strip above the board ("1. e4 e5 2. Nf3 Nc6 …").
18. Put the game actions in a bottom icon bar with labels: Бууж өгөх (flag), Тэнцэх санал (½), Буцаах (undo), Хөлөг эргүүлэх (swap).
19. "Өргийн дүн" dialog: the result, the reason, the rating change "+16" (green) or "−16" (red), and the buttons "Өргөө шинжлэх" / "Шинэ өрөг".

## Task 4. Design system and quality
20. Create a page "Design System": color styles, text styles (H1–H3, body, caption), and components (Button primary/lime/outlined/text, ActionTile, ChoiceChip, TextField, PlayerStrip, Board square states, NavigationBar with 4 tabs: Нүүр, Тоглох, Puzzle, Профайл).
21. Add dark variants for: Тоглох, Офлайн өрөг, Онлайн өрөг, Puzzle, Профайл, Premium.
22. Raise all text below 12pt to at least 12pt, and check WCAG AA contrast.
23. Wire the prototype: Нүүр → Тоглох → Компьютер тохиргоо → Өрөг → Өргийн дүн → Шинжилгээ; Нүүр → Онлайн → Хайж байна → Онлайн өрөг; Puzzle → Өдрийн хязгаар dialog → Premium · Багц → Хүлээгдэж буй; Профайл → Удирдлага → Хугацаа сонгох.

## Done when
- No frame contains "Plus", "Демо" or any other old payment text.
- Every screen in `lib/ui` has a matching frame, and its text matches `lib/mn.dart`.
- The prototype flows in item 23 click through.
- Finish with a short list of the frames you changed and the frames you added.
