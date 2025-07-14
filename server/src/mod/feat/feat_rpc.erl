%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 成就
%%% @end
%%% Created :  9 May 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(feat_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 成就信息
handle(16400, {}, Role = #role{}) ->
    Info = feat:info(Role),
    {reply, {Info}};

%% 领取成就奖励
handle(16402, {Id}, Role = #role{}) ->
    case feat:reward(Role, [Id]) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Id}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
