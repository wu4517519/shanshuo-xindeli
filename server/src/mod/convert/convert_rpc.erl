%%%-------------------------------------------------------------------
%%% @author yzq <741287960@qq.com>
%%% @copyright (C) 2018, yzq
%%% @doc
%%% 资产兑换
%%% @end
%%% Created : 5 June 2018 by yzq
%%%-------------------------------------------------------------------
-module(convert_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% %% 资产兑换
%% handle(23600, {Type, Id}, Role) ->
%%     case convert:convert_assets(Type, Id, Role) of
%%         {false, Reason} ->
%%             {reply, {?false, Reason}};
%%         {ok, NRole} ->
%%             {reply, {?true, <<>>}, NRole}
%%     end;

%%%% 神格许愿状态
%%handle(23601, {}, Role) ->
%%    convert:push_info(Role),
%%    ok;
%%
%%
%%%% 领取礼包
%%handle(23602, {}, Role) ->
%%    case convert:reward(Role) of
%%        {false, Reason} ->
%%            {reply, {?false, Reason}};
%%        {ok, NRole} ->
%%            {reply, {?true, <<>>}, NRole}
%%    end;
%%
%%%% 神格许愿
%%handle(23603, {}, Role) ->
%%    case convert:wish(Role) of
%%        {false, Reason} ->
%%            {reply, {?false, Reason}};
%%        {ok, NRole} ->
%%            {reply, {?true, <<>>}, NRole}
%%    end;

%% 额外奖励比例
handle(23604, {}, Role) ->
    convert:push_ext_rate(Role),
    ok;

%% 点金信息
handle(23606, {}, Role) ->
    convert:push_coin(Role),
    ok;

%% 点金购买
handle(23607, {Id}, Role) ->
    case date:seconds_to_datetime(date:unixtime()) of  %% 为了防止在0点加载点金活动的间隙点金，出现数据对不上的情况，所以加2秒限制
        {_, {0, 0, 0}} ->
            {reply, {?false, <<>>, Id}};
        {_, {0, 0, 1}} ->
            {reply, {?false, <<>>, Id}};
        {_, {0, 0, 2}} ->
            {reply, {?false, <<>>, Id}};
        _ ->
            case convert:buy_coin(Role, Id) of
                {false, Reason} ->
                    {reply, {?false, Reason, Id}};
                {ok, NRole} ->
                    {reply, {?true, <<>>, Id}, NRole}
            end
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
