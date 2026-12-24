extends RefCounted

const UI := {
    "Steering":"Жолоодлого","Wheel":"Хүрд • Wheel","Arrow":"Сум • Arrow","Tilt":"Хазайлт • Tilt",
    "Offline":"Офлайн","Hosting":"Өрөө нээсэн","Joined":"Холбогдсон","Connecting":"Холбож байна","DIRT":"Шороо","ROCK":"Чулуу","MUD":"Шавар","GRASS":"Өвс","SAND":"Элс","AIR":"Агаарт",
    "Stop first":"Эхлээд зогсоно уу","Move within 18 m":"18 м дотор ойрт","Saved":"Хадгаллаа","GPS updated":"GPS шинэчлэгдлээ",
    "Collect water":"Ус авах","Water herd & load milk":"Мал усалж сүү ачих","Sell milk":"Сүү зарах","Return to ger":"Гэртээ харих","Rest at ger":"Гэртээ амар",
    "Walk • WASD / joystick":"Алхах • WASD эсвэл жойстик","Stop before exiting":"Буухаасаа өмнө зогсоно уу","Park brake on • start engine":"Гар тоормостой • хөдөлгүүрээ асаа",
    "SETTINGS":"ТОХИРГОО","NOMAD LIFE  /  SETTINGS":"НОМАД  /  ТОХИРГОО","Graphics":"Дүрс","Controls":"Удирдлага","Audio":"Дуу","Camera":"Камер","General":"Ерөнхий",
    "RESET DEFAULTS":"АНХНЫ ТОХИРГОО","RESUME GAME":"ҮРГЭЛЖЛҮҮЛЭХ","Quality":"Чанар","Very Low":"Маш бага","Low":"Бага","Medium":"Дунд","High":"Өндөр","Ultra":"Дээд",
    "Resolution":"Нягтаршил","Terrain quality":"Газрын дүрслэл","Render scale (%)":"Дүрслэлийн хувь","FPS limit":"Кадрын хязгаар","Unlimited":"Хязгааргүй","Shadow distance":"Сүүдрийн зай","Texture filtering":"Гадаргууны шүүлтүүр",
    "Performance mode":"Хэмнэлттэй горим","Render distance":"Харагдах зай","Shadows":"Сүүдэр","Fog":"Манан","Anti-aliasing":"Ирмэг толийлгох","OFF":"Унтраах",
    "Touch size":"Товчны хэмжээ","Wheel inset":"Хүрдний зай","Pedal lift":"Дөрөөний өндөр","Wipers":"Шил арчигч",
    "Steering sensitivity":"Жолооны мэдрэмж","Control opacity":"Товчны тодрол","Clutch release speed":"Авцуулах хурд","Mobile controls":"Мэдрэгчтэй удирдлага","View":"Харах горим",
    "Orbit":"Тойрох","Cockpit":"Салон","Bumper":"Гупер","Top":"Дээрээс","Cinematic":"Кино","Field of view":"Харах өнцөг","Look sensitivity":"Камерын мэдрэмж",
    "Distance (m)":"Зай (м)","Height (m)":"Өндөр (м)","Smoothing":"Зөөлрүүлэлт","Auto recenter":"Автомат төвлөрөл","Terrain collision":"Газартай мөргөлдөх","Invert horizontal":"Хэвтээ урвуулах","Invert vertical":"Босоо урвуулах","Touch orbit":"Хуруугаар эргүүлэх",
    "Master volume":"Дууны түвшин","Engine volume":"Хөдөлгүүрийн дуу","Engine sound":"Хөдөлгүүрийн чимээ","Mute all":"Дуу хаах","Fullscreen (PC)":"Бүтэн дэлгэц","FPS counter":"Кадр тоолуур","Settings are saved automatically.":"Тохиргоо автоматаар хадгалагдана.",
    "START":"АСААХ","PARK":"ЗОГСООЛ","LIGHT":"ГЭРЭЛ","HORN":"ДОХИО","SIGNAL":"ЭРГЭХ","SERVICE":"ЗАСВАР","SAVE":"ХАДГАЛАХ","LOAD":"СЭРГЭЭХ","RECOVER":"БОСГОХ",
    "Forward":"Урагш","Back":"Арагш","Online":"Онлайн","Connect":"Холбох","Leave":"Гарах","Send":"Илгээх","Add friend":"Найз нэмэх","Offer wool":"Ноос санал болгох","Cloud save":"Үүлэнд хадгалах","Cloud load":"Үүлнээс авах","List car":"Машин зарах","Co-op wool":"Хамтын ноос","Rank":"Байр","Produce":"Үйлдвэрлэх","Copy code":"Код хуулах",
    "Buy ₵10":"Авах ₵10","Buy ₵50":"Авах ₵50","Feed ₵5":"Тэжээл ₵5","Sheep ₵25":"Хонь ₵25","Host":"Үүсгэх","Join":"Нэгдэх","Chat":"Зурвас","Room code • blank creates room":"Өрөөний код • хоосон бол шинэ өрөө"
}

static func install() -> void:
    var resource := Translation.new()
    resource.locale = "mn"
    for key in UI: resource.add_message(key,UI[key])
    for key in preload("res://scripts/steppe/labels.gd").MN:
        resource.add_message(key,preload("res://scripts/steppe/labels.gd").MN[key])
    TranslationServer.add_translation(resource)
