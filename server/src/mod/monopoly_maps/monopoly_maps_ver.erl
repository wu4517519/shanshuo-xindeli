%%----------------------------------------------------
%% 大富翁版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(monopoly_maps_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("monopoly_maps.hrl").

%%版本转换
do(Data = #m_monopoly_maps{ver = ?MONOPOLY_MAPS, stage_list = StageList}) ->
    NewStageList = [do_stage_ver(Stage) || Stage <- StageList],
    {ok, Data#m_monopoly_maps{stage_list = NewStageList}};
do(Data) ->
    ?ERR("大富翁数据版本转换未知旧数据"),
    {ok, Data}.

%%阶段数据结构版本转换
do_stage_ver({stage, Ver = 1, Id, MapId, Pos, Develop, Events, Status, FlagNum, Buffs}) ->
    CombatId = {0, 0, <<>>},
    do_stage_ver({stage, Ver + 1, Id, MapId, Pos, Develop, Events, Status, FlagNum, Buffs, CombatId});
do_stage_ver(Stage = #stage{ver = ?MONOPOLY_STAGE}) ->
    Stage;
do_stage_ver(S) ->
    ?ERR("大富翁阶段版本号转换错误"),
    S.