%%%-------------------------------------------------------------------
%%% @author liwl <liwl@syg.com>
%%% @copyright (C) 2015, liwl
%%% @doc
%%% 仙市数据版本转换
%%% @end
%%% Created : 29 Oct 2015 by liwl <liwl@syg.com>
%%%-------------------------------------------------------------------
-module(market_ver).

%% API
-export([
         silver_shop_ver/1
         , silver_price_ver/1
        ]).

-include("common.hrl").
-include("market_silver.hrl").
-include("market_gold.hrl").

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 小店数据版本转换
silver_shop_ver(Shop = #market_silver_shop{ver = ?market_silver_shop_ver, cells = Cells}) ->
    case shop_cell_ver(Cells, []) of
        {ok, NewCells} ->
            {ok, Shop#market_silver_shop{cells = NewCells}};
        _Err ->
            {false, "商店数据版本转换错误"}
    end.

%% @doc 摊位数据版本转换
shop_cell_ver([], Cells) ->
    {ok, Cells};
shop_cell_ver([Cell | Rest], Cells) ->
    NewCell = do_shop_cell_ver(Cell),
    shop_cell_ver(Rest, [NewCell | Cells]).


do_shop_cell_ver(Cell = #market_silver_shop_cell{ver = ?market_silver_shop_cell_ver}) ->
    Cell.

%% @doc 价格版本转换
silver_price_ver(Price = #market_silver_price{ver = ?market_silver_price_ver}) ->
    {ok, Price};
silver_price_ver(_False) ->
    ?DEBUG("~w", [_False]),
    {false, "铜钱仙市商品价格版本转换错误"}.


%%%===================================================================
%%% Internal functions
%%%===================================================================
