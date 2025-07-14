%%----------------------------------------------------
%% 花火大会版本兼容
%%
%% @author
%%----------------------------------------------------
-module(holiday_petard_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_petard.hrl").

%% @doc 花火大会版本处理
do({m_holiday_petard, Ver = 1, CampId, EndTime, GetRedCount, SendRedCount, SendNotice, MustNotSmall, MustNotBig, PetardReward, RedPacketInfo}) ->
    GetRedInfo = [],
    do({m_holiday_petard, Ver + 1, CampId, EndTime, GetRedCount, SendRedCount, SendNotice, MustNotSmall, MustNotBig, PetardReward, RedPacketInfo, GetRedInfo});
do(MHolidayPetard = #m_holiday_petard{ver = ?M_HOLIDAY_PETARD_VER}) ->
    {ok, MHolidayPetard};
do(MHolidayPetard) ->
    ?ERR("未知的旧数据:~w", [MHolidayPetard]),
    {ok, MHolidayPetard}.
