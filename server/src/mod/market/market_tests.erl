%%%-------------------------------------------------------------------
%%% @author liwl <liwl@syg.com>
%%% @copyright (C) 2016, liwl
%%% @doc
%%% 仙市测试模块
%%% @end
%%% Created :  5 Jan 2016 by liwl <liwl@syg.com>
%%%-------------------------------------------------------------------
-module(market_tests).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("market.hrl").
-include("market_silver.hrl").
-include("market_gold.hrl").

%%%===================================================================
%%% GM命令
%%%===================================================================
-ifdef(enable_gm_cmd).

%% 铜钱仙市
-export([
         gm_check_recover/0
         , gm_recover/0
         , gm_silver_print_price/0
         , gm_silver_reset/0
        ]).

%% 银币仙市
-export([
         gm_gold_lookup/1
         , gm_gold_lookup_items/3
         , gm_gold_refresh/0
         , gm_gold_set/5
        ]).

%%%===================================================================
%%% 铜钱仙市
%%%===================================================================

%% 查看回购列表
gm_check_recover() ->
    F = fun(#market_silver_price{recover_num = Num, item_base_id = ItemBaseId}, Acc) when Num > 0 ->
                ItemName = item:attr(name, ItemBaseId),
                Msg = util:flist("base_id:~w, name:~ts, 回购数量:~w~n", [ItemBaseId, ItemName, Num]),
                [Msg | Acc];
           (_, Acc) -> Acc
        end,
    Rtn = ets:foldl(F, [], market_silver_price_tab),
    case Rtn of
        [_ | _] -> string:join(Rtn, ",");
        _ -> util:flist("没有需要回购道具")
    end.

%% 回购
gm_recover() ->
    case ?CALL(market_silver, server_recover) of
        {ok, ShopList} ->
            F = fun(#market_silver_shop{name = Name, cells = Cells}, Acc) ->
                        Msg = util:flist("name:~ts, 摊位信息:~w~n", [Name, Cells]),
                        [Msg | Acc];
                   (_, Acc) -> Acc
                end,
            Rtn = lists:foldl(F, [], ShopList),
            case Rtn of
                [_|_] -> string:join(Rtn, ",");
                _ -> util:flist("没有可以回购的物品")
            end;
        _ -> util:flist("没有可以回购的物品")
    end.

%% 打印价格
gm_silver_print_price() ->
    F = fun(#market_silver_price{item_base_id = ItemBaseId, price = Price, deal_price = DealPrice}, Acc) ->
                ItemName = item:attr(name, ItemBaseId),
                Msg = util:flist("base_id:~w, name:~ts, 当前价格:~w, 当日成交价格列表:~w~n",
                                 [ItemBaseId, ItemName, Price, DealPrice]),
                [Msg | Acc];
           (_, Acc) -> Acc
        end,
    Rtn = ets:foldl(F, [], market_silver_price_tab),
    string:join(Rtn, ",").

%% 重置铜钱仙市
gm_silver_reset() ->
    market_silver ! reset,
    util:flist("重置铜钱仙市完成").

%%%===================================================================
%%% 银币仙市
%%%===================================================================

%% 查询数据
gm_gold_lookup(BaseId) ->
    case catch ets:lookup(market_gold_item_tab, BaseId) of
        [#market_gold_item{stock = Stock, init_stock = InitStock, init_price = InitPirce, margin = Margin}] ->
            case item_data:get(BaseId) of
                #item_base{name = Name} ->
                    util:flist("查询银币仙市数据[BaseId:~w][name:~ts][当前库存:~w][当日起始库存:~w][当日起始价格:~w][幅度:~w]",
                               [BaseId, Name, Stock, InitStock, InitPirce, Margin]);
                _False ->
                    util:flist("查询银币仙市数据错误，不存在物品[BaseId:~w]", [BaseId])
            end;
        _ ->
            util:flist("查询银币仙市数据错误[BaseId:~w]", [BaseId])
    end.

%% 查询分类列表
gm_gold_lookup_items(Catalg1, Catalg2, Role) ->
    CurWorldLev = 0, %% world_lev:get_world_lev(Role),
    Catalg = {Catalg1, Catalg2},
    case market_gold_data:get_catalg_world_lev(Catalg) of
        CatalgWorldLev when CurWorldLev >= CatalgWorldLev ->
            Ids = market_gold_data:get_catalg_items(Catalg),
            NewIds = [Id || {Id, ItemWorldLev} <- Ids, ItemWorldLev =< CurWorldLev],
            Items = market_gold:get_items(NewIds, []),
            BaseIds = [Id || #market_gold_item{base_id = Id} <- Items],
            util:flist("查询仙市类别[Catalg1:~w][Catalg2:~w]~n列表:~w", [Catalg1, Catalg2, BaseIds]);
        _WorldLev ->
            util:flist("查询仙市类别数据错误[Catalg1:~w][Catalg2:~w]", [Catalg1, Catalg2])
    end.

%% 重置银币仙市
gm_gold_refresh() ->
    case ?CALL(market_gold, reset) of
        {ok, List} ->
            F = fun(#market_gold_item{base_id = BaseId, stock = Stock, init_stock = InitStock, init_price = InitPirce, margin = Margin}, Acc) ->
                        Name = item:attr(name, BaseId),
                        Args = [BaseId, Name, Stock, InitStock, InitPirce, Margin],
                        Msg = util:flist("[BaseId:~w][name:~ts][当前库存:~w][当日起始库存:~w][当日起始价格:~w][幅度:~w]~n",
                                         Args),
                        [Msg | Acc];
                   (_, Acc) -> Acc
                end,
            Rtn = lists:foldl(F, [], List),
            case Rtn of
                [_|_] -> string:join(Rtn, ",");
                _ -> util:flist("没有要更新的物品")
            end;
        _ -> util:flist("刷新失败")
    end.

%% 设置银币仙市道具数据
gm_gold_set(BaseId, CurPrice, InitPrice, Stock, Role) ->
    case catch ets:lookup(market_gold_item_tab, BaseId) of
        [Item = #market_gold_item{}] ->
            Item1 = case CurPrice >= 0 of
                        true -> Item#market_gold_item{cur_price = CurPrice};
                        false -> Item
                    end,
            Item2 = case InitPrice >= 0 of
                        true -> Item1#market_gold_item{init_price = InitPrice};
                        false -> Item1
                    end,
            Item3 = case Stock >= 0 of
                        true -> Item2#market_gold_item{stock = Stock};
                        false -> Item2
                    end,
            NewItem = Item3,
            catch ets:insert(market_gold_item_tab, NewItem),
            catch dets:insert(market_gold_item_tab, NewItem),
            role:link_send(Role, 23518, {[NewItem]}),
            util:flist("设置金市[id:~w]数据成功", [BaseId]);
        _ -> util:flist("设置金市数据失败，未知的道具[id:~w]", [BaseId])
    end.

-endif.
