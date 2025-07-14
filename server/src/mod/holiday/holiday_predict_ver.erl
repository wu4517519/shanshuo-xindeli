%%----------------------------------------------------
%% 版本兼容
%%
%% @author
%%----------------------------------------------------
-module(holiday_predict_ver).
-export([
    do_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_predict.hrl").

%% @doc 松果宝藏版本处理
-spec do_ver(tuple()) -> {false, binary()} | {ok, #m_holiday_predict{}}.
do_ver(MHolidayPredict = #m_holiday_predict{ver = ?m_holiday_predict, info = List}) ->
    NewList = [do_info_ver(Info) || Info<- List],
    {ok, MHolidayPredict#m_holiday_predict{ver = ?m_holiday_predict, info = NewList}};
do_ver(MHolidayPredict) ->
    ?ERR("松果宝藏版本转换失败:~w", [MHolidayPredict]),
    {false, ?T("松果宝藏版本转换失败")}.


do_info_ver({holiday_predict_info, Type, Count, BuyList, RandList}) ->
    do_info_ver({holiday_predict_info, Type, Count, BuyList, RandList, 0});
do_info_ver(Info = #holiday_predict_info{}) ->
    Info.
