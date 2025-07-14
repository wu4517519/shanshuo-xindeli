%%----------------------------------------------------
%% 版本兼容
%%
%% @author
%%----------------------------------------------------
-module(holiday_accumulate_ver).
-export([
    do_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_accumulate.hrl").

%% @doc 积天豪礼版本处理
-spec do_ver(tuple()) -> {false, binary()} | {ok, #m_holiday_accumulate{}}.
do_ver(MHolidayAccumulate = #m_holiday_accumulate{ver = Ver = 1,period = Period}) ->
    NewAward = holiday_accumulate:init_award(Period),       %% 2019.07.25 全服更新重置奖励
    do_ver(MHolidayAccumulate#m_holiday_accumulate{ver = Ver + 1, award = NewAward});
do_ver(MHolidayAccumulate = #m_holiday_accumulate{ver = ?m_holiday_accumulate_ver}) ->
    {ok, MHolidayAccumulate};
do_ver(MHolidayAccumulate) ->
    ?ERR("积天豪礼版本转换失败:~w", [MHolidayAccumulate]),
    {false, ?T("积天豪礼版本转换失败")}.

