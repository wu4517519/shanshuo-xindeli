%%----------------------------------------------------
%% 订阅特权版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(subscriber_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("subscriber.hrl").

%%版本转换
do({m_subscriber, Ver = 1, Id, BuyUnixTime, RewardDays}) ->
    IsPoint = ?true,
    do({m_subscriber, Ver + 1, Id, BuyUnixTime, RewardDays, IsPoint});
do(Data = #m_subscriber{ver = ?SUBSCRIBER_VER}) ->
    {ok, Data};
do(Data) ->
    ?ERR("订阅特权版本转换未知旧数据"),
    {ok, Data}.
