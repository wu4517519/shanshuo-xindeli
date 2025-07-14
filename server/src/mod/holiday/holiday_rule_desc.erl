%%----------------------------------------------------
% 描述展示类活动处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_rule_desc).
-export([
    qry/2
]).
-include("common.hrl").
-include("role.hrl").
-include("trigger.hrl").
-include("holiday.hrl").
%% @doc 查询活动数据
-spec qry(#holiday{}, #role{}) -> {error, bitstring()} | tuple().
qry(#holiday{end_time = EndTime, cli_reward = CliReward, item_effect = ItemEff}, _Role) ->
    Now = date:unixtime(),
    RankList = [],
    RewardData = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, [], CliReward, RankList}.
