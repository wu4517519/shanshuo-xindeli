%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 签到
%%% @end
%%% Created : 10 May 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(checkin_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("checkin.hrl").
-include("city.hrl").

%% 签到信息
handle(14100, {}, Role = #role{}) ->
    Info = checkin:info(Role),
    {reply, Info};

%% 领取签到奖励
handle(14101, {}, Role = #role{m_checkin = #m_checkin{day = Day, status = Status}}) ->
    case checkin:reward(Role) of
        {ok, NewRole = #role{m_checkin = #m_checkin{day = NewDay, status = NewStatus}}} ->
            {reply, {?true, <<>>, NewDay, NewStatus}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Day, Status}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
