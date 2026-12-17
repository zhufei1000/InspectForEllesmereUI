
-- Thanks to BLizzatron

local _, ns = ...

if (GetLocale() ~= "ruRU") then return end

ns.L = setmetatable({
    PaperDollTrackModeTip = "Прогресс всегда отображается рядом со значком независимо от положения уровня предмета.",
    CharacterSheetTip = "Список с кнопкой рекомендаций на вкладке экипировки.",
    StatsTip = "Требуется список экипировки цели. Сравнение отображается справа от списка.",
    InspectNameFont = "Шрифт имени игрока",
    InspectItemFont = "Шрифт названия предмета",
    PaperDollOutsideTrack = "Прогресс улучшения рядом со значком",
    PaperDollSockets = "Показывать самоцветы и гнёзда",
    PaperDollNoEnchant = "Нет чар",
    PaperDollEnchant = "Показывать чары на экипировке персонажа",
    ItemLevelTrackColorTip = "Если отключено, цвет зависит от пути улучшения или герба для изготовления. Неизвестные уровни отображаются белым.",
    PaperDollItemLevelOutsideString = "Уровень предмета рядом со значком персонажа",
    DefaultFont = "По умолчанию",
    ChatFontNormal = "Чат",
    GameFontNormal = "Игра",
    QuestFont = "Задания",
    CombatLogFont = "Журнал боя",
    EnableItemLevel             = "Показывать уровень предметов",
    ShowColoredItemLevelString  = "Окрашивать уровень предмета по качеству",
    ShowItemSlotString = "Названия ячеек на значках предметов",
    ShowInspectAngularBorder    = "Прямоугольные рамки окна осмотра",
    ShowInspectColoredLabel     = "Подсвечивать названия ячеек осмотра",
    ShowCharacterItemSheet = "Список экипировки справа от персонажа",
    ShowInspectItemSheet        = "Список экипировки осматриваемой цели",
    ShowOwnFrameWhenInspecting  = "Показывать своё окно экипировки при осмотре",
    ShowItemStats = "Сравнение характеристик при осмотре",
    ShowInspectItemSetSummary   = "Сводка комплектов экипировки",
    ShowPluginGreenState        = "Префиксы второстепенных характеристик",
    AltEquipment                = "ALT экипировка",
    GuildNews                   = "Новости гильдии",
    Other                       = "Прочие окна",
    CraftedEquipment            = "Крафт",
    VenomforgedEquipment         = "Вознесенный ядокованый",
    NoUpgradeTrack              = "Без пути улучшения",
    LoadingGemInfo              = "Загрузка данных о самоцветах…",
    EnchantedEquipment          = "Зачаровано",
    ShowGearDurability          = "Прочность снаряжения",
    GearDurabilityAnchorPoint   = "Положение прочности",
}, {__index = ns.L})
