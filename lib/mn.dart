// mn.dart — аппын бүх монгол текст.
// Дэлгэц дээрх үгийг солих бол зөвхөн эндээс өөрчилнө.
abstract final class Mn {
  static const undoUpdate =
      'Буцаах үйлдлийг идэвхжүүлэхийн тулд серверийг шинэчилнэ үү.';

  // ───── Гарааны урхи ─────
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

  // ───── Нүүр хуудас ба доод цэс ─────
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

  // ───── Компьютертэй тоглох, нийтлэг тоглолт ─────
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

  // ───── Өрөг дуусах шалтгаан ба дүрсний нэр ─────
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
  static const back = "Буцах";
  static const active = "Үргэлжилж буй өрөг";
  static const guest = "Зочин";

  // ───── Нэвтрэх, бүртгүүлэх, нууц үг ─────
  static const account = "Миний бүртгэл";
  static const login = "Нэвтрэх";
  static const signup = "Бүртгүүлэх";
  static const logout = "Гарах";
  static const email = "Имэйл";
  static const forgotPassword = 'Нууц үгээ мартсан уу?';
  static const recoverPassword = 'Нууц үг сэргээх';
  static const sendRecovery = 'Сэргээх холбоос авах';
  static const recoveryInstructions =
      'ShatarPlus-д бүртгүүлсэн имэйл хаягаа оруулна уу.';
  static const recoveryNetworkError =
      'Сэргээх хүсэлт серверт хүрч чадсангүй. Интернет холболтоо шалгаад дахин оролдоно уу.';
  static const recoveryMailError =
      'Имэйл илгээхэд алдаа гарлаа. Админ ShatarPlus-ийн имэйл илгээх тохиргоог шалгах шаардлагатай.';
  static const recoveryRequestFailed =
      'Сервер сэргээх хүсэлтийг гүйцэтгэж чадсангүй. Дахин оролдоно уу.';
  static const recoverySent =
      'Хэрэв энэ хаяг бүртгэлтэй бол сэргээх холбоос очно. Ирсэн захиа болон спам хавтсаа шалгаад, хамгийн сүүлийн холбоосыг нээнэ үү.';
  static const recoveryInvalid =
      'Холбоосын хугацаа дууссан эсвэл аль хэдийн ашиглагдсан байна. Эндээс шинэ холбоос аваарай.';
  static const newPassword = 'Шинэ нууц үг';
  static const confirmNewPassword = 'Шинэ нууц үгээ давтах';
  static const newPasswordRule = 'Шинэ нууц үг 6-аас доошгүй тэмдэгттэй байна.';
  static const differentPassword = 'Өмнөхөөсөө өөр нууц үг сонгоно уу.';
  static const passwordMismatch = 'Оруулсан хоёр нууц үг зөрж байна.';
  static const savePassword = 'Нууц үг хадгалах';
  static const passwordUpdated = 'Нууц үг шинэчлэгдлээ.';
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

  // ───── Шатрын бодлого ─────
  static const puzzles = "Шатрын бодлого";
  static const puzzleDesc = "Зөв нүүдлийн дарааллыг олоорой.";
  static const openPuzzle = "Бодлого эхлүүлэх";
  static const another = "Дараагийн бодлого";
  static const hint = "Санамж";
  static const solved = "Зөв бодлоо!";
  static const failed = "Нүүдэл тохирсонгүй.";
  static const noPuzzle = "Одоогоор бодлого алга.";
  static const sideToMove = "нүүх ээлжтэй";

  // ───── Өргийн шинжилгээ ─────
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

  // ───── Premium эрх ─────
  static const membership = 'Premium эрх';
  static const premium = 'ShatarPlus Premium';
  static const premiumSub =
      'Хязгааргүй бодлого, шинжилгээ · Админ баталгаажуулна';
  static const freePlan = 'Үнэгүй';
  static const freeFeatures = [
    'Компьютертэй 5 түвшинд тоглох',
    'Найзтайгаа нэг төхөөрөмж дээр тоглох',
    'Гарааны урхины хичээл',
    'Онлайн рейтингтэй өрөг (бүртгэлтэй)',
    'Өдөрт 5 бодлого, 1 өргийн шинжилгээ',
  ];
  static const premiumFeatures = [
    'Үнэгүй багцын бүх боломж',
    'Хязгааргүй бодлого бодох',
    'Хязгааргүй өргийн шинжилгээ',
    'Профайл дээр Premium тэмдэг',
  ];
  static const paidActive = 'Premium идэвхтэй';
  static const paymentPending = 'Админ хүсэлтийг шалгаж байна';
  static const paymentHelp =
      'Хүсэлт илгээхэд админ руу очно. Админ шалгаж баталгаажуулсны дараа Premium нээгдэнэ.';
  static const reference = 'Гүйлгээний дугаар';
  static const submitPayment = 'Premium хүсэлт илгээх';

  // ───── Урьдчилсан нүүдэл ─────
  static const premoveSet = 'Урьдчилсан нүүдэл';
  static const premoveHint = 'урьдчилж нүүж болно';

  // ───── Админы хэсэг ─────
  static const adminConsole = 'ShatarPlus Админ';
  static const dashboard = 'Самбар';
  static const requests = 'Хүсэлтүүд';
  static const signedInAs = 'Нэвтэрсэн хаяг';
  static const statUsers = 'Хэрэглэгч';
  static const statPremium = 'Идэвхтэй Premium';
  static const statPending = 'Хүлээгдэж буй хүсэлт';
  static const statGames = 'Өнөөдрийн онлайн өрөг';
  static const adminRole = 'Админ';
  static const premiumShort = 'Premium';
  static const premiumRequest = 'Premium хүсэлт';
  static const adminAccount =
      'Админ данс тоглох боломжгүй. Тоглохдоо энгийн хэрэглэгчийн данс ашиглана уу.';
  static const checkStatus = 'Төлөв шинэчлэх';
  static const pendingHelp =
      'Админ шилжүүлгийг тулгаж баталгаажуулахад таны Premium эрх нээгдэнэ.';
  static const rejectedHelp =
      'Админ өмнөх хүсэлтийг баталгаажуулсангүй. Шаардлагатай бол админтай холбогдоод дахин илгээнэ үү.';
  static const validThrough = 'Ашиглах сүүлийн өдөр';
  static const chooseExpiry = 'Premium дуусах өдрийг сонгох';
  static const invalidReference =
      'Гүйлгээний дугаараа 3–100 тэмдэгтээр бичнэ үү.';
  static const paymentInbox = 'Premium хүсэлтүүд';
  static const noPayments = 'Шалгах хүсэлт алга.';
  static const approve = 'Батлах';
  static const reject = 'Татгалзах';
  static const paymentUsed = 'Энэ гүйлгээг өмнө нь баталгаажуулсан байна.';
  static const selfReview = 'Өөрийн хүсэлтийг өөр админаар батлуулна уу.';
  static const alreadyActive = 'Таны Premium эрх идэвхтэй байна.';

  // ───── Өдрийн эрхийн хязгаар ─────
  static const limitReached = 'Өнөөдрийн үнэгүй эрх дууслаа';
  static const limitHelp =
      'Улаанбаатарын цагаар шөнө дунд шинэчлэгдэнэ. Хязгааргүй ашиглахыг хүсвэл Premium хүсэлт илгээнэ үү.';
  static const remaining = 'Өнөөдөр үлдсэн';
  static const freeHint = 'Үнэгүй: өдөрт 5 бодлого, 1 шинжилгээ.';
  static const loginForOnline =
      'Онлайн өрөг болон бодлогын явц, рейтинг хадгалахын тулд үнэгүй бүртгэлээр нэвтэрнэ үү.';

  // ───── Найзтайгаа тоглох ─────
  static const passPlay = 'Найзтайгаа тоглох';
  static const passPlaySub = 'Нэг төхөөрөмж дээр 2 тоглогч · Бүртгэлгүй';
  static const flipEachTurn = 'Ээлж бүрт хөлгийг эргүүлэх';
  static const whiteToMove = 'Цагааны нүүдэл';
  static const blackToMove = 'Харын нүүдэл';
  static const whiteWins = 'Цагаан хожлоо';
  static const blackWins = 'Хар хожлоо';
  static const flipBoard = 'Хөлөг эргүүлэх';

  // ───── Нүүр хуудасны нэмэлт текст ─────
  static const greeting = 'Сайн байна уу';
  static const guestHelp =
      'Компьютер, найзтайгаа бүртгэлгүй тоглоорой. Онлайн тоглохдоо үнэгүй бүртгүүлнэ.';
  static const train = 'Дасгал ба хичээл';
  static const quickPlay = 'Онлайн өрөг';
  static const quickPlayHelp =
      'Хугацаагаа сонгоод ойролцоо рейтингтэй өрсөлдөгч олно.';

  // ───── Админ: бодлого нэмэх ─────
  static const admin = "Удирдлага";
  static const users = "Хэрэглэгчид";
  static const addPuzzle = "Бодлого нэмэх";
  static const fen = "Эхний байрлал (FEN)";
  static const sequence = "Нүүдлүүд (UCI)";
  static const themes = "Сэдвүүд";
  static const saved = "Хадгаллаа.";
  static const invalidPuzzle =
      "Байрлал, нүүдлийн дараалал болон рейтингийг шалгана уу.";
  static const adminHelp =
      "Эхний нүүдэл нь өрсөлдөгчийн бэлтгэх нүүдэл. Дараа нь бодогчийн нүүдлийг оруулна уу.";

  // ───── Онлайн тоглолт ─────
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

  // ───── Бодлогын дараалал ─────
  static const puzzleGroup = 'Бүлэг';
  static const puzzleProgress = 'Нийт ахиц';
  static const nextPuzzle = 'Дараагийн бодлого';
  static const resumePuzzle = 'Бодлогоо үргэлжлүүлэх';
  static const puzzleLocked = 'Өмнөх бодлогоо бодсоны дараа энэ нээгдэнэ.';
  static const allSolved =
      'Бүх бодлогыг бодож дууслаа. Бодсон бодлогоо давтаж болно.';
  static const stateSolved = 'бодсон';
  static const stateOpen = 'нээлттэй';
  static const stateLocked = 'түгжээтэй';
  static const checkingMove = 'Шалгаж байна…';
  static const correctMove = 'Зөв. Үргэлжлүүлээрэй.';
  static const puzzleList = 'Бодлогын жагсаалт';
  static const puzzleFree = 'Өнөөдөр үлдсэн шинэ бодлого';
  static const unlimited = 'хязгааргүй';
  static const replayFree = 'Бодсон бодлогыг давтахад өдрийн эрх хасагдахгүй.';

  // ───── Тоглогч, админы нэвтрэлт ─────
  static const playerRole = 'Тоглогч';
  static const welcome = 'Тавтай морил';
  static const playerLoginHelp =
      'Рейтинг, бодлогын ахиц, найзуудаа хадгалахын тулд нэвтэрнэ үү.';
  static const adminLogin = 'Админаар нэвтрэх';
  static const adminLoginHelp =
      'Зөвхөн удирдлагын эрхтэй данс нэвтэрнэ. Эрхийг сервер шалгана.';
  static const notAdmin =
      'Энэ данс админ эрхгүй байна. «Тоглогч» хэсгээр нэвтэрнэ үү.';
  static const noAccount = 'Бүртгэлгүй юу? Бүртгүүлэх';
  static const haveAccount = 'Бүртгэлтэй юу? Нэвтрэх';
  static const hidePassword = 'Нууц үгийг нуух';

  // ───── Хичээл ─────
  static const lessons = 'Хичээл';
  static const lessonsDone = 'хичээл дууссан';
  static const continueLesson = 'Үргэлжлүүлэх хичээл';
  static const continueAction = 'Үргэлжлүүлэх';
  static const lessonGoal = 'Зорилго';
  static const attackGoal = 'Өрсөлдөгчийн алдааг ашиглаж урхиа гүйцээгээрэй.';
  static const defendGoal = 'Урхинд орохгүй зөв хариуг олоорой.';
  static const startPosition = 'Эхлэх байрлал';
  static const startLesson = 'Хичээлийг эхлүүлэх';
  static const opponentReply = 'Өрсөлдөгчийн хариу';
  static const lessonIdea = 'Гол санаа';
  static const completed = 'Дууссан';
  static const exercisesDone = 'дасгал';
  static const famousTraps = 'Алдартай урхи';
  static const historicGames = 'Түүхэн өргөөс';

  // ───── Админ: самбараас бодлого үүсгэх ─────
  static const addPuzzleShort = 'Бодлого';
  static const pickPosition = '1. Байрлалаа сонгох';
  static const pickPositionHelp =
      'Хоёр талын нүүдлийг самбар дээр тоглуулж, бодлого эхлэх байрлалд хүрнэ үү.';
  static const useFen = 'FEN-ээр байрлал оруулах (нэмэлт)';
  static const loadFen = 'Байрлалыг ачаалах';
  static const resetBoard = 'Эхнээс нь';
  static const createFromPosition = 'Энэ байрлалаас бодлого үүсгэх';
  static const recordSolution = '2. Шийдлийг бүртгэх';
  static const changePosition = 'Байрлалаа солих';
  static const previewSolution = '3. Шийдлийг үзэх';
  static const preview = 'Урьдчилж үзэх';
  static const editSolution = 'Шийдлийг засах';
  static const savePuzzle = 'Бодлогыг хадгалах';
  static const setupMove = 'Өрсөлдөгчийн бэлтгэх нүүдэл';
  static const solverMove = 'Бодогчийн зөв нүүдэл';
  static const autoReply = 'Өрсөлдөгчийн автомат хариу';
  static const nowRecording = 'Одоо бүртгэх';
  static const recordedMoves = 'Хадгалагдах нүүдлүүд';
  static const solutionReady =
      'Шийдэл бодогчийн нүүдлээр дууссан тул хадгалж болно. Үргэлжлүүлбэл дараагийн автомат хариуг нүүнэ үү.';
  static const solutionNeedsSolver = 'Шийдэл бодогчийн нүүдлээр дуусах ёстой.';
  static const gameOverHere =
      'Энэ байрлалд өрөг дууссан тул бодлого үүсгэх боломжгүй.';
  static const ratingRule = 'Рейтингийг 100–4000 хооронд бичнэ үү.';
  static const themesHelp =
      'Жишээ: мад, endgame. Таслал эсвэл зайгаар тусгаарлана.';
  static const invalidThemes =
      'Сэдэв тус бүр үсэг, тоо, зураасаас бүрдэнэ. Дээд тал нь 12 сэдэв.';
  static const invalidPosition = 'Байрлал шатрын дүрэмд нийцэхгүй байна.';
  static const invalidLine = 'Нүүдлийн дараалал дүрэмд нийцэхгүй байна.';
  static const puzzleSaved = 'Хадгаллаа. Бодлогын дугаар';
  static const puzzleExists = 'Энэ бодлого өмнө нь хадгалагдсан. Дугаар';
  static const newPuzzle = 'Шинэ бодлого';
  static const previous = 'Өмнөх';
  static const next = 'Дараах';
  static const forbidden = 'Энэ үйлдлийг зөвхөн админ хийнэ.';

  // ───── Найзууд ─────
  static const friends = 'Найзууд';
  static const friendsSub = 'Хайх, хүсэлт илгээх, найзын жагсаалт';
  static const findFriend = 'Найз хайх';
  static const byId = 'ID-аар';
  static const byName = 'Нэрээр';
  static const playerId = 'Тоглогчийн ID';
  static const idHelp = '8 тэмдэгттэй ID-г бүтнээр нь оруулна уу.';
  static const nameHelp = 'Нэрийн 2-оос доошгүй үсгийг оруулна уу.';
  static const search = 'Хайх';
  static const notFound = 'Тохирох тоглогч олдсонгүй.';
  static const copyId = 'ID хуулах';
  static const idCopied = 'Тоглогчийн ID-г хууллаа.';
  static const sendRequest = 'Хүсэлт илгээх';
  static const pendingRequest = 'Хүлээгдэж буй';
  static const incoming = 'Ирсэн хүсэлт';
  static const outgoing = 'Илгээсэн хүсэлт';
  static const cancelRequest = 'Цуцлах';
  static const removeFriend = 'Найзаас хасах';
  static const removeFriendConfirm = 'Энэ тоглогчийг найзаас хасах уу?';
  static const isFriend = 'Найз';
  static const noFriends =
      'Одоогоор найз алга. ID эсвэл нэрээр нь хайж хүсэлт илгээгээрэй.';
  static const requestSent = 'Найзын хүсэлт илгээлээ.';
  static const nowFriends = 'Та хоёр найз боллоо.';
  static const selfRequest = 'Өөртөө хүсэлт илгээх боломжгүй.';
  static const alreadyRequested = 'Энэ тоглогчид хүсэлт илгээсэн байна.';
  static const alreadyFriends = 'Та хоёр аль хэдийн найз байна.';
  static const requestMissing =
      'Хүсэлт өөрчлөгдсөн байна. Жагсаалтаа шинэчилнэ үү.';
  static const requestLimit =
      'Хариу хүлээж буй хүсэлт 50-д хүрсэн байна. Заримыг нь цуцална уу.';
  static const searchLimit =
      'Хэт олон удаа хайлаа. Нэг минутын дараа дахин оролдоно уу.';
  static const friendCount = 'найз';
  static const requestCount = 'шинэ хүсэлт';
  static const loginForFriends = 'Найз нэмэхийн тулд нэвтэрнэ үү.';

  // ───── Найзтайгаа онлайнаар тоглох ─────
  static const playFriendOnline = 'Онлайнаар тоглох';
  static const timeEach = 'Тоглох минут';
  static String minuteCount(int n) => '$n минут';
  static const friendGameUnrated =
      'Тоглогч бүр ийм хугацаатай. Найзын өрөг рейтингэд нөлөөлөхгүй.';
  static const invite = 'Урих';
  static const inviteWaiting =
      'Найзынхаа хариуг хүлээж байна. Энэ дэлгэцээс гарвал урилга цуцлагдана.';
  static const cancelInvite = 'Урилгаа цуцлах';
  static const inviteClosed = 'Найз тань урилгыг хүлээж авсангүй.';
  static const counterOffer = 'Найз тань өөр хугацаа санал болголоо:';
  static const otherTime = 'Өөр хугацаа';
  static String invited(String name, int n) =>
      '$name таныг $n минутын онлайн өрөгт урьж байна.';
  static const notFriends = 'Зөвхөн найзаа өрөгт урина.';
  static const inGame =
      'Танд дуусаагүй онлайн өрөг байна. «Онлайн тоглох» хэсгээс үргэлжлүүлнэ үү.';
  static const friendInGame = 'Найз тань одоо өөр өрөг тоглож байна.';
  static const inviteMissing = 'Урилга цуцлагдсан эсвэл өөрчлөгдсөн байна.';

  // ───── Профайл ─────
  static const progress = 'Ахиц';
  static const gameHistory = 'Өргийн түүх';
  static const allGames = 'Бүх өргийг үзэх';
  static const noGames = 'Онлайнаар тоглож дууссан өрөг энд хадгалагдана.';
  static const resultWon = 'Хожсон';
  static const resultLost = 'Хожигдсон';

  // ───── Тохиргоо ─────
  static const settings = 'Тохиргоо';
  static const settingsSub = 'Тоглолт, бүртгэл, аппын тухай';
  static const gameplay = 'Тоглолт';
  static const showCoordinates = 'Самбарын координат';
  static const showCoordinatesSub = 'Захын нүдэнд a–h, 1–8 тэмдэглэгээ';
  static const showLegalMoves = 'Нүүж болох нүдний тэмдэг';
  static const showLegalMovesSub = 'Хөлөг сонгоход очих нүднүүдийг тэмдэглэнэ';
  static const autoFlipDefault = 'Ээлж бүрт самбар эргүүлэх';
  static const autoFlipDefaultSub = '«Найзтайгаа тоглох» өргийн анхны сонголт';
  static const accountSection = 'Бүртгэл';
  static const about = 'Аппын тухай';
  static const version = 'Хувилбар';
  static const appVersion = '1.0.0'; // pubspec.yaml-ийн version-тэй ижил
  static const logoutConfirm = 'Бүртгэлээсээ гарах уу?';
}
