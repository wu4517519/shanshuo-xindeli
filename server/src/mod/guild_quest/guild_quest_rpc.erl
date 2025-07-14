%%----------------------------------------------------
%%  公会活跃任务RPC
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild_quest_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 基本信息
handle(16900, {}, Role) ->
    guild_quest:push_base(Role),
    ok;

%% 任务信息
handle(16901, {}, Role) ->
    guild_quest:push_list(Role),
    ok;

%% 提交任务
handle(16903, {Id}, Role) ->
    case guild_quest:commit(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 升级处理
handle(16904, {}, Role) ->
    case guild_quest:uplev(Role) of 
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, ?T("升级成功")}, NRole}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
