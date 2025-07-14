%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 等级好礼
%%% @end
%%% Created : 25 Aug 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(lev_gift_rpc).

-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 等级好礼信息
handle(21200, {}, Role) ->
    lev_gift:gifts_info(Role),
    ok;

%% 领取等级奖励
handle(21201, {Id}, Role) ->
    case lev_gift:reward(Role, Id) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, 0}}
    end;

%% 领取等级奖励
handle(21210, {}, Role) ->
    star_gift:info(Role),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
