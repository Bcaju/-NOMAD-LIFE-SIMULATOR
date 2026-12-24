extends RefCounted

const MN := {
    "Run":"Гүйх","Jump":"Үсрэх","Ger":"Гэр","Exit / Enter":"Буух / Суух",
    "Horse":"Морь","Menu":"Цэс","Close":"Хаах","Door":"Хаалга","Hood":"Капот",
    "Boot":"Багаж","Paint":"Өнгө","Plate":"Дугаар","Suspension":"Амортизатор",
    "Parts":"Сэлбэг","Trailer":"Чиргүүл","Free car":"Гаргах","Character":"Дүр",
    "Deel":"Дээл","Hat":"Малгай","Boots":"Гутал","Eat":"Идэх","Drink":"Уух",
    "Hay":"Өвс","Feed":"Тэжээх","Milk":"Саах","Wool":"Ноос","Sell goods":"Зарах",
    "Bankhar":"Банхар","Find":"Эрэх","Lasso":"Уургалах","Race":"Уралдах",
    "Fence":"Хашаа","House":"Байшин","Barn":"Саравч","Solar":"Нарны хавтан",
    "Garage+":"Гарааш барих","Chair":"Сандал","Enter ger":"Орох / Гарах",
    "Move chair":"Сандал зөөх","Wood":"Түлээ","Stove":"Гал түлэх","Job offer":"Ажилд орох",
    "Work":"Ажиллах","Daily":"Даалгавар","Festival":"Баяр","Save":"Хадгалах",
    "Restore auto":"Сэргээх","Town":"Сум","Garage":"Гарааш","Lake":"Нуур","Fuel":"Шатахуун",
    "Market":"Зах","Forest":"Ой","Bridge":"Гүүр","Plot":"Газар","South":"Өмнөд",
    "North":"Хойд","Pass":"Даваа","Gobi":"Говь","Khangai":"Хангай","Aimag":"Аймаг",
    "Loan":"Зээл","Repay":"Төлөх","Shop":"Дэлгүүр","Taxi":"Такси","Freight":"Ачаа",
    "Deliver":"Хүргэх","Business":"Бизнес","Collect":"Орлого","Buy plot":"Газар авах",
    "Build ger":"Гэр барих","Move ger":"Нүүх","Sheep":"Хонь","Goat":"Ямаа",
    "Cattle":"Үхэр","Camel":"Тэмээ","Sell sheep":"Хонь зарах","Graze":"Бэлчээх",
    "Herd":"Мал туух","Breed":"Төллүүлэх","Cook":"Хоол хийх","Sleep":"Унтах",
    "Fish":"Загасчлах","Hunt":"Ан хийх","Wash":"Угаах","Repair":"Засах",
    "Auto":"Машин","Life":"Амьдрал","Build":"Барилга","Phone":"Утас","Tow":"Чирэх",
    "Bank":"Банк","Listings":"Зар","Company":"Компани","Rest":"Амрах","Job":"Ажил",
    "Buy sheep":"Хонь авах","Blizzard":"Шуурга","Dzud":"Зуд","Clear":"Цэлмэг",
    "Fire":"Түймэр","Naadam":"Наадам","Tsagaan Sar":"Цагаан сар","Flood":"Үер","Drought":"Ган"
}

static func apply(root: Node, mn: bool) -> void:
    for item in root.find_children("*","Button",true,false):
        if item is OptionButton: continue
        if not item.has_meta("source"): item.set_meta("source",item.text)
        var original: String = item.get_meta("source")
        var label := original.get_slice(" ₮",0)
        if MN.has(label): item.text = original.replace(label,MN[label]) if mn else original
    for tabs in root.find_children("*","TabContainer",true,false):
        for i in tabs.get_tab_count():
            var title: String = tabs.get_tab_control(i).name
            tabs.set_tab_title(i,MN.get(title,title) if mn else title)
