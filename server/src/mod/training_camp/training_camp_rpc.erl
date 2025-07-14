%%----------------------------------------------------
%%  新手训练营
%%
%% @author linguohui
%%----------------------------------------------------
-module(training_camp_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("training_camp.hrl").

%% 请求完成情况
handle(27600, {}, Role) ->
    training_camp:push(Role, 27600),
    ok;

%% 开始挑战
handle(27601, {Id, FormationType, PosInfo}, Role) ->
    case training_camp:train(Role, Id, FormationType, PosInfo) of
        ok ->
            {reply, {?true, <<>>}};
        {false, Reason} ->
            {reply, {?false, Reason}};
        _ ->
            {reply, {?false, ?T("训练失败")}}
    end;

%% 请求进入
handle(27602, {Id}, Role) ->
    case training_camp:enter(Role, Id) of
        {ok, Flag, FormationFlag, NewRole} ->
            {reply, {?true, <<>>, Flag, FormationFlag}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason, ?false, ?false}};
        _ ->
            {reply, {?false, ?T("请求训练失败"), ?false, ?false}}
    end;

%% 点击阵法图标
handle(27603, {Id}, Role = #role{m_training_camp = TrainingCamp = #m_training_camp{formation_id = FormationId}}) ->
    case lists:member(Id, FormationId) of
        true ->
            ok;
        _ ->
            NewFormationId = [Id | FormationId],
            NewTrainingCamp = TrainingCamp#m_training_camp{formation_id = NewFormationId},
            NewRole = Role#role{m_training_camp = NewTrainingCamp},
            {ok, NewRole}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
