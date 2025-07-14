%%%-------------------------------------------------------------------
%  副本版本转换
%% @author yzq<741287960@qq.com>
%%%-------------------------------------------------------------------
-module(dungeon_ver).
-export([
         do/1
         ,do_stone/1
         ]).

-include("common.hrl").
-include("dungeon.hrl").
-include("dungeon_stone.hrl").

do({m_dungeon, Ver = 1,
    Mode, CharpterId, DunId, MaxDunId, LstHookTime, List,
    DropIdx, ExtReward}
) ->
    NewVer = Ver + 1,
    BuffList = [],
    MDungeon = {m_dungeon, NewVer,
        Mode, CharpterId, DunId, MaxDunId, LstHookTime, List,
        DropIdx, ExtReward, BuffList
    },
    do(MDungeon);
do({m_dungeon, Ver = 2,
    Mode, CharpterId, DunId, MaxDunId, LstHookTime, List,
    DropIdx, ExtReward, BuffList}
) ->
    FastCombatAddTime = 0,
    AutoCombatId = 0,
    AutoCombatNum = 0,
    AutoCombatItems = [],
    MDungeon = {m_dungeon, Ver + 1,
        Mode, CharpterId, DunId, MaxDunId, LstHookTime, List,
        DropIdx, ExtReward, BuffList, FastCombatAddTime, AutoCombatId, AutoCombatNum, AutoCombatItems
    },
    do(MDungeon);
do({m_dungeon, Ver = 3,
    Mode, CharpterId, DunId, MaxDunId, LstHookTime, List,
    DropIdx, ExtReward, BuffList, FastCombatAddTime, AutoCombatId, AutoCombatNum, AutoCombatItems}
) ->
    ChapterAwards = [],
    MDungeon = {m_dungeon, Ver + 1,
        Mode, CharpterId, DunId, MaxDunId, LstHookTime, List,
        DropIdx, ExtReward, BuffList, FastCombatAddTime, AutoCombatId, AutoCombatNum, AutoCombatItems, ChapterAwards
    },
    do(MDungeon);
do({m_dungeon, Ver = 4,
    Mode, CharpterId, DunId, MaxDunId, LstHookTime, List,
    DropIdx, ExtReward, BuffList, FastCombatAddTime, AutoCombatId, AutoCombatNum, AutoCombatItems, ChapterAwards}
) ->
    IsFirst = 1,
    MDungeon = {m_dungeon, Ver + 1,
        Mode, CharpterId, DunId, MaxDunId, LstHookTime, List,
        DropIdx, ExtReward, BuffList, FastCombatAddTime, AutoCombatId, AutoCombatNum, AutoCombatItems, ChapterAwards, IsFirst
    },
    do(MDungeon);
do({m_dungeon, Ver = 5,
    Mode, CharpterId, DunId, MaxDunId, LstHookTime, List,
    DropIdx, ExtReward, BuffList, FastCombatAddTime, AutoCombatId, AutoCombatNum, AutoCombatItems, ChapterAwards, IsFirst}
) ->
    AccHookTime = 0,
    AccHookItems = [],
    MDungeon = {m_dungeon, Ver + 1,
        Mode, CharpterId, DunId, MaxDunId, LstHookTime, List,
        DropIdx, ExtReward, BuffList, FastCombatAddTime, AutoCombatId, AutoCombatNum, AutoCombatItems, ChapterAwards, IsFirst,
        AccHookTime, AccHookItems
    },
    do(MDungeon);
do(MDungeon = #m_dungeon{ver = ?M_DUNGEON_VER}) ->
    {ok, MDungeon};
do(MDungeon) ->
    ?ERR("未知的旧数据:~w", [MDungeon]),
    {false, ?T("副本数据转换失败")}.

%% @doc 材料副本版本处理
-spec do_stone(tuple()) -> {false, binary()} | {ok, #m_dun_stone{}}.
do_stone({m_dun_stone, Ver = 1, HadNum, CanNum, BuyNum, PassId}) ->
    List = [],
    do_stone({m_dun_stone, Ver + 1, HadNum, CanNum, BuyNum, PassId, List});
do_stone({m_dun_stone, Ver = 2, HadNum, CanNum, BuyNum, PassId, _}) ->
    List = [],  %% 更改为记录类型次数
    PassDun = [],
    do_stone({m_dun_stone, Ver + 1, HadNum, CanNum, BuyNum, PassId, List, PassDun});
do_stone(MDunStone = #m_dun_stone{ver = ?M_DUN_STONE_VER}) ->
    {ok, MDunStone};
do_stone(_MDunStone) ->
    ?ERR("材料副本版本转换失败:~w", [_MDunStone]),
    {false, ?T("材料副本版本转换失败")}.
