%%----------------------------------------------------
%  积分商城RPC
%% @author liufenglin
%%----------------------------------------------------
-module(exchange_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("exchange.hrl").
-include("var.hrl").
-include("game_assets.hrl").

%% 兑换商店商品当天已购买次数
handle(13401, {Type}, Role) ->
    IsHalf = var:get_var(Role, day, ?var_day_exchange_half, 0),
    case exchange:buy_num_list(Role, Type) of
        {false, Msg} ->
            {reply, {?false, Msg, Type, IsHalf, []}};
        List ->
            {reply, {?true, <<>>, Type, IsHalf, List}}
    end;

%% 兑换
handle(13402, {EId, ENum}, Role) ->
    Type = case exchange_data:get_by_eid(EId) of
               #exchange_data{type = Type1} ->
                   Type1;
               _ -> 0
           end,
    case exchange:buy(Role, EId, ENum) of
        {false, ErrMsg} ->
            IsHalf = var:get_var(Role, day, ?var_day_exchange_half, 0),
            {reply, {?false, Type, EId, IsHalf, [], ErrMsg}, Role};
        {ok, Role2} ->
            IsHalf = var:get_var(Role2, day, ?var_day_exchange_half, 0),
            ExtList = exchange:get_ext(Role2, EId),
            {reply, {?true, Type, EId, IsHalf, ExtList, <<>>}, Role2}
    end;

%% 请求神秘商店数据
handle(13403, {Type}, Role) ->
    case exchange:is_mystery(Type) of
        false ->
            {reply, {Type, ?false, ?T("该商城类型错误"), 0, 0, 0, 0, []}};
        _ ->
            case exchange:mystery(Role, Type) of
                {false, Msg} ->
                    {reply, {Type, ?false, Msg, 0, 0, 0, 0, []}};
                {ok,Count, FreeCount, Num, RefreshTime, List, NRole} ->
                    {reply, {Type, ?true, <<>>, Count, FreeCount, Num, RefreshTime, List}, NRole}
            end
    end;

%% 自动刷新
handle(13405, {Type}, Role) ->
    case exchange:is_mystery(Type) of
        false ->
            {reply, {Type, ?false, ?T("该商城类型错误"), 0, 0, 0, 0, []}};
        _ ->
            case exchange:check_refresh_cd(Type) of
                ok ->
                    case exchange:mystery_refresh(Role, Type) of
                        {false, Msg} ->
                            {reply, {Type, ?false, Msg, 0, 0, 0, 0, []}};
                        {ok,Count, FreeCount, Num, RefreshTime, List, NRole} ->
                            {reply, {Type, ?true, <<>>, Count, FreeCount, Num, RefreshTime, List}, NRole}
                    end;
                _ ->
                    {reply, {Type, ?false, ?T("您的手速太快了，请慢一点~"), 0, 0, 0, 0, []}}
            end
    end;

%% 神秘商店购买
handle(13407, {Order, Type, BuyType, ENum}, Role) ->
    case exchange:is_mystery(Type) of
        false ->
            {reply, {?false, ?T("该商城类型错误"), Order, 0}};
        _ ->
            case exchange:mystery_buy(Role, Order, Type, BuyType, ENum) of
                {false, Msg} ->
                    {reply, {?false, Msg, Order, ENum, Type}};
                {ok, NRole} ->
                    {reply, {?true, <<>>, Order, ENum, Type}, NRole}
            end
    end;

%%%% 神格兑换
%%handle(13419, {Num}, Role) ->
%%    case exchange:exchange_soul(Role, Num) of
%%        {false, Reason} ->
%%            {reply, {?false, Reason}};
%%        {ok, NRole} ->
%%            {reply, {?true, <<>>}, NRole}
%%    end;

handle(_Cmd, _Data, _Role) -> {error, unknown_cmd}.
