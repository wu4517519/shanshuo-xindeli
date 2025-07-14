%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 头像
%%% @end
%%% Created : 13 Sep 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(avatar_rpc).

-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 头像框列表
handle(21500, {}, Role) ->
    Frames = avatar:frames(Role),
    {reply, {Frames}};

%% 使用头像框
handle(21501, {BaseId}, Role) ->
    case avatar:use(Role, BaseId) of
        {ok, NewRole} ->
            notice:alert(NewRole, ?T("设置成功")),
            {ok, NewRole};
        {false, Msg} ->
            notice:alert(Role, Msg),
            {ok}
    end;

%% 激活头像框
handle(21503, {BaseId}, Role) ->
    role:send_buff_begin(),
    case avatar:activate(Role, #{base_id => BaseId}) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            notice:alert(NewRole, ?T("成功激活")),
            {ok, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            notice:alert(Role, Msg),
            {ok}
    end;

%% 获取属性加成信息
handle(21504, {}, Role) ->
    List = profile_attr:attr_list(Role),
    {reply, {List}};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
