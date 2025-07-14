%%----------------------------------------------------
%% 转盘活动 版本转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(dial_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("dial.hrl").

do(MDial = #m_dial{ver = ?m_dial, info = Info}) ->
    NewInfo = [do_info_ver(Data) || Data <- Info],
    {ok, MDial#m_dial{info = NewInfo}};
do(MDial) ->
    ?ERR("未知的旧数据:~w", [MDial]),
    false.

do_info_ver({dial_info, Type, Count, Lucky, LuckyAward, List, AwardList, DayAwardList,  FristType, EndTime, RandLists}) ->
    PosLimitCount = [],
    ItemLimitCount = [],
    do_info_ver({dial_info, Type, Count, Lucky, LuckyAward, List, AwardList, DayAwardList,  FristType, EndTime, RandLists, PosLimitCount, ItemLimitCount});
do_info_ver({dial_info, Type, Count, Lucky, LuckyAward, List, AwardList, DayAwardList,  FristType, EndTime, RandLists, PosLimitCount, ItemLimitCount}) ->
    {dial_info, Type, Count, Lucky, LuckyAward, List, AwardList, DayAwardList,  FristType, EndTime, RandLists, PosLimitCount, ItemLimitCount}.