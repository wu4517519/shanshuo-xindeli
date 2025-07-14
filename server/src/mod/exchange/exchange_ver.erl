%%----------------------------------------------------
%% 商店数据转换
%%
%% @author yzq
%%----------------------------------------------------
-module(exchange_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("exchange.hrl").

do(Role = #role{m_exchange = MExchange = #m_shop{items = Items}}) ->
    NewItems = do_ref(Items),
    {ok, Role#role{m_exchange = MExchange#m_shop{items = NewItems}}};
do(Role) ->
    ?ERR("未知的旧数据:~w", [Role]),
    {ok, Role}.

do_ref(RefItems) when is_list(RefItems)->
    [ {Type, [ do_ref_item(ExchangeRef) || ExchangeRef <- RefList]} || {Type, RefList}  <- RefItems];
do_ref(RefItems) ->
    RefItems.

do_ref_item({exchange_ref, TypeType, Lev, Type, Order, ItemBid, ItemName, ItemNum, Pro, Price, PayType, HasBuy, ItemType, Label, Discount, LimitCount,
    AssetsRange, PayType2, Flag, Item}) ->
    Id = 0,
    LimitDay = 0,
    LimitWeek = 0,
    LimitMonth = 0,
    do_ref_item({exchange_ref, TypeType, Lev, Type, Order, ItemBid, ItemName, ItemNum, Pro, Price, PayType, HasBuy, ItemType, Label, Discount, LimitCount,
        AssetsRange, PayType2, Flag, Item, Id, LimitDay, LimitWeek, LimitMonth});
do_ref_item({exchange_ref, TypeType, Lev, Type, Order, ItemBid, ItemName, ItemNum, Pro, Price, PayType, HasBuy, ItemType, Label, Discount, LimitCount,
    AssetsRange, PayType2, Flag, Item, Id, LimitDay, LimitWeek, LimitMonth}) ->
    ItemDesc = <<>>,
    do_ref_item({exchange_ref, TypeType, Lev, Type, Order, ItemBid, ItemName, ItemNum, Pro, Price, PayType, HasBuy, ItemType, Label, Discount, LimitCount,
        AssetsRange, PayType2, Flag, Item, Id, LimitDay, LimitWeek, LimitMonth, ItemDesc});
do_ref_item(ExchangeRef = #exchange_ref{item = []}) ->
    ExchangeRef;
do_ref_item(ExchangeRef = #exchange_ref{item = Item}) ->
    ExchangeRef#exchange_ref{item = item_ver:do(Item, #{})};
do_ref_item(ExchangeRef) ->
    ExchangeRef.
