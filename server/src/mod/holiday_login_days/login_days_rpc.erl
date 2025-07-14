%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 七日登录
%%% @end
%%% Created :  9 Aug 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(login_days_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 获取信息
handle(21100, {}, Role) ->
    {StatusList, Type} = login_days:info(Role),
    {reply, {StatusList, Type}};

%% 领取奖励
handle(21101, {Day}, Role) ->
    case login_days:reward(Role, Day) of
        {ok, Msg, NewRole} ->
            {reply, {?true, Msg, Day}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Day}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
