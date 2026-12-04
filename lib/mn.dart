abstract final class Mn {
  static const undoUpdate =
      'Буцаах үйлдлийг идэвхжүүлэхийн тулд серверийг шинэчилнэ үү.';
  static const openings = 'Гарааны урхи';
  static const openingsSub = 'Урхи тавьж, хамгаалах нүүдлээ давтаарай.';
  static const attack = 'Урхи тавих';
  static const defend = 'Хамгаалах';
  static const setupLine = 'Энэ байрлалд хүрсэн нүүдлүүд';
  static const lessonStep = 'Алхам';
  static const lessonWrong =
      'Энэ хичээлийн өөр нүүдлийг хайгаарай. Дахин оролдож болно.';
  static const lessonDone = 'Дасгалыг дуусгалаа';
  static const restartLesson = 'Дахин давтах';
  static const videoChapter = 'Бичлэгээс үзэх';
  static const nextLesson = 'Дараагийн хичээл';
  static const showMove = 'Нүүдлийг харах';
  static const linkCopied = 'Бичлэгийн холбоосыг хууллаа.';
  static const otherLessons = 'Нэмэлт дасгал';

  static const brand = "ShatarPlus";
  static const home = "Нүүр";
  static const play = "Тоглох";
  static const puzzle = "Puzzle";
  static const profile = "Профайл";
  static const lobby = "Тоглоомын өрөө";
  static const homeTitle = "Шатрын танхим";
  static const choose = "Тоглох хэлбэр";
  static const offline = "Компьютертэй тоглох";
  static const online = "Онлайн тоглох";
  static const local = "Офлайн";
  static const live = "Онлайн";
  static const heroTop = "ӨДРИЙН ДАСГАЛ";
  static const heroTitle = "Нүүдлээ\nолоорой.";
  static const heroBody = "Тактикийн бодлогоор ур чадвараа сориорой.";
  static const heroButton = "Бодлого бодох";
  static const practice = "Дасгал";
  static const offlineSub = "5 түвшин · Рейтинггүй";
  static const onlineSub = "3, 5, 10 минут · Рейтингтэй";
  static const setup = "Өргийн тохиргоо";
  static const color = "Таны тал";
  static const white = "Цагаан";
  static const black = "Хар";
  static const level = "Түвшин";
  static const levels = ["Анхан", "Хялбар", "Дунд", "Хүнд", "Маш хүнд"];
  static const start = "Өрөг эхлүүлэх";
  static const resume = "Өргөө үргэлжлүүлэх";
  static const computer = "Компьютер";
  static const you = "Та";
  static const player = "Тоглогч";
  static const turn = "Таны нүүдэл";
  static const thinking = "Бодож байна…";
  static const waiting = "Өрсөлдөгчийн нүүдэл";
  static const check = "Шаг";
  static const undo = "Буцаах";
  static const resign = "Бууж өгөх";
  static const resignConfirm = "Энэ өрөгт бууж өгөх үү?";
  static const cancel = "Болих";
  static const close = "Хаах";
  static const review = "Өргийг харах";
  static const newGame = "Шинэ өрөг";
  static const replace = "Одоогийн өргийг дуусгаад шинэ өрөг эхлүүлэх үү?";
  static const moves = "Нүүдлийн түүх";
  static const noMoves = "Эхний нүүдлийг хүлээж байна.";
  static const captured = "Авсан хөлөг";
  static const promotion = "Хүүгээ дэвшүүлэх";
  static const won = "Та хожлоо";
  static const lost = "Та хожигдлоо";
  static const draw = "Тэнцлээ";
  static const finished = "Өрөг дууслаа";
  static const reasons = {
    "mate": "Мад",
    "stalemate": "Пат",
    "material": "Мадлах хүч хүрэлцэхгүй",
    "repetition": "Байрлал гурав давтагдсан",
    "fifty": "50 нүүдлийн дүрэм",
    "resign": "Бууж өгсөн",
    "agreement": "Тэнцэхээр тохиролцсон",
    "timeout": "Хугацаа дууссан",
  };
  static const pieces = {
    "p": "Хүү",
    "n": "Морь",
    "b": "Тэмээ",
    "r": "Тэрэг",
    "q": "Бэрс",
    "k": "Ноён",
  };
  static const theme = "Өнгөний горим солих";
  static const back = "Буцах";
  static const active = "Үргэлжилж буй өрөг";
  static const guest = "Зочин";
  static const account = "Миний бүртгэл";
  static const login = "Нэвтрэх";
  static const signup = "Бүртгүүлэх";
  static const logout = "Гарах";
  static const email = "Имэйл";
  static const password = "Нууц үг";
  static const username = "Хэрэглэгчийн нэр";
  static const rating = "Рейтинг";
  static const usernameRule = "Нэрээ 2–24 тэмдэгтээр оруулна уу.";
  static const passwordRule =
      "Имэйл болон 6-аас доошгүй тэмдэгттэй нууц үг оруулна уу.";
  static const confirmEmail =
      "Баталгаажуулах холбоосоо имэйлийн ирсэн захиа болон спам хавтаснаас шалгана уу. Өмнө нь баталгаажуулсан бол нэвтэрч болно.";
  static const emailUnconfirmed =
      "Энэ имэйлээ баталгаажуулсны дараа нэвтэрнэ. Холбоос ирээгүй бол дахин илгээнэ үү.";
  static const resendEmail = "Баталгаажуулах имэйлийг дахин илгээх";
  static const emailSenderRestricted =
      "Имэйл илгээгчийн тохиргоо энэ хаяг руу захиа илгээхийг зөвшөөрөөгүй байна. Аппын админд мэдэгдэнэ үү.";
  static const emailSendFailed =
      "Сервер баталгаажуулах захиаг илгээж чадсангүй. Дахин давтагдвал аппын админд мэдэгдэнэ үү.";
  static const emailRateLimit =
      "Имэйл илгээх хязгаарт хүрсэн байна. Түр хүлээгээд дахин оролдоно уу.";
  static const invalidEmail = "Имэйл хаягаа шалгана уу.";
  static const existingUser =
      "Энэ имэйлээр бүртгэл үүссэн байна. Нэвтрэх хэсэгт орно уу.";
  static const signupFailed =
      "Бүртгэлийн хүсэлт амжилтгүй боллоо. Холболтоо шалгаад дахин оролдоно уу.";
  static const authError = "Имэйл, нууц үг эсвэл баталгаажуулалтаа шалгана уу.";
  static const offlineConfig =
      "Сүлжээний үйлдлийг идэвхжүүлэхийн тулд README-ийн дагуу Supabase холбоно уу.";
  static const signPrompt = "Энэ хэсгийг ашиглахын тулд нэвтэрнэ үү.";
  static const error =
      "Холболт эсвэл оруулсан мэдээллээ шалгаад дахин оролдоно уу.";
  static const retry = "Дахин оролдох";
  static const busy = "Түр хүлээнэ үү…";
  static const puzzles = "Шатрын бодлого";
  static const puzzleDesc = "Зөв нүүдлийн дарааллыг олоорой.";
  static const openPuzzle = "Бодлого эхлүүлэх";
  static const another = "Дараагийн бодлого";
  static const hint = "Санамж";
  static const solved = "Зөв бодлоо!";
  static const failed = "Нүүдэл тохирсонгүй.";
  static const freePuzzle = "Үнэгүй эрхээр өдөрт 3 бодлого бодно.";
  static const noPuzzle = "Одоогоор бодлого алга.";
  static const sideToMove = "нүүх ээлжтэй";
  static const analysis = "Өргийн шинжилгээ";
  static const analyze = "Өргөө шинжлэх";
  static const analyzing = "Нүүдлийг шинжилж байна";
  static const graph = "Цагааны байрлалын үнэлгээ";
  static const analysisHint =
      "Дээшлэхэд цагааны, доошлоход харын байрлал давуу.";
  static const best = "Шилдэг";
  static const good = "Сайн";
  static const inaccuracy = "Оновчгүй";
  static const mistake = "Алдаа";
  static const blunder = "Ноцтой алдаа";
  static const expected = "Шилдэг нүүдэл";
  static const freeAnalysis = "Үнэгүй эрхээр өдөрт 1 өрөг шинжилнэ.";
  static const plus = "ShatarPlus Plus";
  static const plusActive = "Plus идэвхтэй";
  static const plusDesc =
      "Бодлого болон өргийн шинжилгээг хязгааргүй ашиглана.";
  static const activate = "Plus идэвхжүүлэх";
  static const demo = "Демо эрх · Төлбөргүй";
  static const limit = "Өнөөдрийн эрх дууслаа";
  static const reset = "Улаанбаатарын цагаар шөнө дунд эрх шинэчлэгдэнэ.";
  static const plan = "Багц";
  static const free = "Үнэгүй";
  static const remaining = "Үлдсэн эрх";
  static const admin = "Удирдлага";
  static const users = "Хэрэглэгчид";
  static const addPuzzle = "Бодлого нэмэх";
  static const fen = "Эхний байрлал (FEN)";
  static const sequence = "Нүүдлүүд (UCI)";
  static const themes = "Сэдвүүд";
  static const saved = "Хадгаллаа.";
  static const invalidPuzzle =
      "Байрлал, нүүдлийн дараалал болон рейтинкийг шалгана уу.";
  static const adminHelp =
      "Эхний нүүдэл нь өрсөлдөгчийн бэлтгэх нүүдэл. Дараа нь бодогчийн нүүдлийг оруулна уу.";
  static const control = "Хугацаа";
  static const minutes = "мин";
  static const find = "Өрсөлдөгч хайх";
  static const searching = "Ойролцоо рейтингтэй өрсөлдөгч хайж байна…";
  static const stop = "Хайлтыг зогсоох";
  static const offer = "Тэнцэх санал";
  static const offered = "Санал илгээсэн";
  static const drawRequest = "Өрсөлдөгч тэнцэх санал тавилаа.";
  static const accept = "Зөвшөөрөх";
  static const decline = "Татгалзах";
  static const clockSync = "Хугацааг шинэчилж байна…";
  static const history = "Дууссан өргүүд";
  static const none = "Дууссан өрөг алга.";
  static const older = "Цааш үзэх";
  static const mode = "Тоглох горим";
  static const result = "Дүн";
  static const last = "Сүүлийн өрөг";
  static const square = "Нүд";
  static const viewGame = "Өрөг үзэх";
  static const signInFirst = "Нэвтэрч онлайн тоглох";
  static const yourColor = "Таны өнгө";
  static const change = "Солих";
  static const offlineResult = "Рейтинггүй өрөг";
  static const loadError = "Мэдээллийг авч чадсангүй.";
  static const openProfile = "Профайл нээх";
  static const tryAnalysis = "Шинжилгээг үргэлжлүүлэх";
  static const from = "Эхлэх нүд";
  static const to = "Очих нүд";
  static const savedAnalysis = "Хадгалсан шинжилгээ";
  static const showPassword = "Нууц үгийг харуулах";
  static const opponent = "Өрсөлдөгч";
  static const hintSquare = "Энэ нүдний хөлгөөр нүүнэ";
  static const position = "Байрлал";
  static const resendWait = "Дахин илгээх хүртэл";
  static const seconds = "сек";
  static const tryAgain = "Дахин шалгах";
}
