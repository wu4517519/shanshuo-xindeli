%%%-------------------------------------------------------------------
%  召唤版本转换
%% @author yzq<741287960@qq.com>
%%%-------------------------------------------------------------------
-module(recruit_ver).
-export([
         do/1
         ]).

-include("common.hrl").
-include("recruit.hrl").

do({m_recruit, Ver = 1, FreeCdEnd, List, ConvertList, ConvertState}
) ->
    NewVer = Ver + 1,
    MRecruit = {m_recruit, NewVer, FreeCdEnd, List, ConvertList, ConvertState, []},
    do(MRecruit);
do({m_recruit, Ver = 2, FreeCdEnd, List, ConvertList, ConvertState, HolidayList}
) ->
    NewVer = Ver + 1,
    HolyEqmLottery = [],
    Logs = [],
    MRecruit = {m_recruit, NewVer, FreeCdEnd, List, ConvertList, ConvertState, HolidayList, HolyEqmLottery, Logs},
    do(MRecruit);
do({m_recruit, Ver = 3, FreeCdEnd, List, ConvertList, ConvertState, HolidayList, HolyEqmLottery, Logs}
) ->
    NewVer = Ver + 1,
    HolidaySpriteLotteryList = [],
    MRecruit = {m_recruit, NewVer, FreeCdEnd, List, ConvertList, ConvertState, HolidayList, HolyEqmLottery, Logs, HolidaySpriteLotteryList},
    do(MRecruit);
do({m_recruit, Ver = 4, FreeCdEnd, List, ConvertList, ConvertState, HolidayList, HolyEqmLottery, Logs, HolidaySpriteLotteryList}
) ->
    NewVer = Ver + 1,
    SpriteLuckyIds = [],
    MRecruit = {m_recruit, NewVer, FreeCdEnd, List, ConvertList, ConvertState, HolidayList, HolyEqmLottery, Logs, HolidaySpriteLotteryList, SpriteLuckyIds},
    do(MRecruit);
do({m_recruit, Ver = 5, FreeCdEnd, List, ConvertList, ConvertState, HolidayList, HolyEqmLottery, Logs, HolidaySpriteLotteryList, SpriteLuckyIds}
) ->
    NewVer = Ver + 1,
    HolyEqmLuckyIds = [],
    MRecruit = {m_recruit, NewVer, FreeCdEnd, List, ConvertList, ConvertState, HolidayList, HolyEqmLottery, Logs, HolidaySpriteLotteryList, SpriteLuckyIds, HolyEqmLuckyIds},
    do(MRecruit);
do({m_recruit, Ver = 6, FreeCdEnd, List, ConvertList, ConvertState, HolidayList, HolyEqmLottery, Logs, HolidaySpriteLotteryList, SpriteLuckyIds, HolyEqmLuckyIds}
) ->
    NewVer = Ver + 1,
    AllScore = 0,
    MRecruit = {m_recruit, NewVer, FreeCdEnd, List, ConvertList, ConvertState, HolidayList, HolyEqmLottery, Logs, HolidaySpriteLotteryList, SpriteLuckyIds, HolyEqmLuckyIds, AllScore},
    do(MRecruit);
do(MRecruit = #m_recruit{ver = ?recruit_ver}) ->
    {ok, MRecruit};
do(MRecruit) ->
    ?ERR("未知的旧数据:~w", [MRecruit]),
    {false, ?T("召唤数据转换失败")}.
