%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 称号
%%% @end
%%% Created : 18 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(honor_rpc).

-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 称号列表
handle(23300, {}, Role) ->
    {ok, Used, Frames} = honor:info(Role),
    {reply, {Used, Frames}};

%% 使用称号
handle(23301, {BaseId}, Role) ->
    case honor:use(Role, BaseId) of
        {ok, NewRole} ->
            notice:alert(NewRole, ?T("设置成功")),
            {ok, NewRole};
        {false, Msg} ->
            notice:alert(Role, Msg),
            {ok}
    end;

%% 激活称号
handle(23303, {BaseId}, Role) ->
    role:send_buff_begin(),
    case honor:activate(Role, #{base_id => BaseId}) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            notice:alert(NewRole, ?T("成功激活")),
            {ok, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            notice:alert(Role, Msg),
            {ok}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
