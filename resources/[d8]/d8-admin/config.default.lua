-- d8-admin: default settings.
-- Server owners: change these in config.lua (Day8 makes it from this file on the first start, and updates never
-- overwrite it).
--
-- Who may use the menu: players with 7 Days to Die permission level 0 (serveradmin.xml), and everyone you allow:
--   add_ace group.moderator d8admin.use allow
--   add_ace group.moderator d8admin.kick allow
--   add_principal identifier.steam:76561198000000000 group.moderator
-- The ace of each action is d8admin.<name>: teleport, heal, revive, kill, freeze, message, kick, ban, spectate,
-- modes (fly, noclip, god mode, invisible) and names. Someone with d8admin.use but without an action's ace sees
-- the menu without that button.
--
-- What staff does here is written to the audit log of Day8's admin panel when that is on (day8_admin true).
Config = {
    -- Key that opens the menu (players can change it in their key settings). /admin does the same.
    Key = 'F6',
    -- Seconds between two updates of the player names on the map and compass while "Player names" is on
    NamesSeconds = 3,
    -- Ban lengths offered in the menu
    BanDurations = { '1h', '12h', '1d', '7d', '30d', 'permanent' },
    -- Giving items: /giveitem <player | all> <item> [amount] [quality] (also from the server console) and the Items page.
    -- Admins may always; others need Ace (one player) or EveryoneAce (everyone at once):
    --   add_ace group.moderator d8admin.give allow
    Give = {
        Enabled = true,
        Ace = 'd8admin.give',
        EveryoneAce = 'd8admin.giveall',
        MaxAmount = 10000,          -- the most at a time
        Tell = true,                -- the player gets a line about it
        Message = 'Staff gave you {amount}x {item}.',
        Never = {},                 -- items that may never be given, e.g. { 'gunBotT3JunkDrone' }
    },
}
