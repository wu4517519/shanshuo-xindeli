%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 活跃度RPC
%%% @end
%%% Created : 11 May 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(activity_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 活跃已领取宝箱
handle(20300, {}, Role) ->
    BoxL = activity:box(Role),
    {reply, {BoxL}};

%% 领取活跃宝箱
handle(20301, {Activity}, Role) ->
    case activity:reward(Role, Activity) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Activity}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Activity}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
