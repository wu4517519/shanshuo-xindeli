%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 战力礼包
%%% @end
%%% Created : 30 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(power_gift_rpc).

-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%%%% 战力礼包信息
%%handle(23400, {}, Role) ->
%%    case power_gift:gifts_info(Role) of
%%        {ok, Gifts} ->
%%            {reply, {Gifts}};
%%        _ ->
%%            {ok}
%%    end;
%%
%%handle(23402, {}, Role) ->
%%    Status = power_gift:get_label_status(Role),
%%    {reply, {Status}};
%%
%%%% 领取战力礼包奖励
%%handle(23403, {Id}, Role) ->
%%    case power_gift:gain(Role, Id) of
%%        {ok, NewRole} ->
%%            {reply, {?true, <<>>, Id}, NewRole};
%%        {false, Msg} ->
%%            {reply, {?false, Msg, 0}}
%%    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
