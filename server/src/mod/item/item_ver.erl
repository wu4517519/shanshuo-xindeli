%%----------------------------------------------------
%% 物品版本转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(item_ver).
-export([
    do/2
]).
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").

do({item, Ver = 2, Id, BaseId, Bind, LookId, Type, Quality, Craft, Step, Quantity, Pos, ExpireType, ExpireTime, Enchant,
    FailEnchant, Attr, MainAttr, ExtraAttr, Score, AllScore, Extra, Data, Price, SetId, Career, GemStones, StarLev, BreakCount}, Cache) ->
    NewVer = Ver + 1,
    JewelryAttr = [],
    NewItem = {item, NewVer, Id, BaseId, Bind, LookId, Type, Quality, Craft, Step, Quantity, Pos, ExpireType, ExpireTime, Enchant,
        FailEnchant, Attr, MainAttr, ExtraAttr, Score, AllScore, Extra, Data, Price, SetId, Career, GemStones, StarLev, BreakCount, JewelryAttr},
    do(NewItem, Cache);
do(Item = #item{ver = ?item_ver}, _) ->
    Item;
do(Item, _) ->
    ?ERR("未知的旧数据:~w", [Item]),
    Item.
