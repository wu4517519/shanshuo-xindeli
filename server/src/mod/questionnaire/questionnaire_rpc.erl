%%----------------------------------------------------
% 问卷RPC
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(questionnaire_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 获取问卷状态
handle(24600, {}, Role) ->
    questionnaire:push_status(Role),
    ok;

%% 获取答卷基本内容
handle(24601, {}, Role) ->
    {reply, {questionnaire:get_quest(Role)}};

%% 获取答卷题目列表 
handle(24602, {}, Role) ->
    {reply, {questionnaire:quest_list(Role)}};

%% 提交答卷
handle(24603, {RetList}, Role) ->
    case questionnaire:sumbit(Role, RetList) of 
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 领取奖励
handle(24604, {}, Role) ->
    case questionnaire:award(Role) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
