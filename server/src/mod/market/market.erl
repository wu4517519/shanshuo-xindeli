%%%-------------------------------------------------------------------
%%% @author liwl <liwl@syg.com>
%%% @copyright (C) 2015, liwl
%%% @doc
%%% 市场
%%% @end
%%% Created : 13 Nov 2015 by liwl <liwl@syg.com>
%%%-------------------------------------------------------------------
-module(market).

%% API
-export([
         query_all_price/2
         , query_priority_price/2
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("notice.hrl").
-include("log.hrl").
-include("item.hrl").
-include("gain.hrl").
-include("assets.hrl").
-include("market_gold.hrl").
-include("market_silver.hrl").
-include("market.hrl").

-define(buy_source, [market_gold, market_silver, market_gold_invisible, market_gold_exchange]).

%%%===================================================================
%%% API
%%%===================================================================

%%--------------------------------------------------------------------
%% @doc
%% 查询
%% @end
%%--------------------------------------------------------------------
query_all_price(Ids, Role) ->
    case get_item_priority(Ids, []) of
        false ->
            false;
        NewIds ->
            query_priority_price(NewIds, Role)
    end.

query_priority_price(Ids, Role) ->
    %% Query = sort_priority(Ids, []),
    case query_priority_price(Ids, Role, []) of
        false ->
            false;
        Acc ->
            {ok, Acc}
    end.

query_priority_price([], _Role, Acc) ->
    Acc;
query_priority_price([{Id, Priority} | Rest], Role, Acc) ->
    case do_query_priority_price(Priority, Id, Role) of
        {ok, MarketPrice = #market_price{}} ->
            query_priority_price(Rest, Role, [MarketPrice | Acc]);
        _ ->
            ?ERR("获取市场价格失败[Id:~w][source:~w]", [Id, Priority]),
            false
    end.

%% @doc 查询市场物品价格的优先级
get_item_priority([], Acc) ->
    Acc;
get_item_priority([BaseId | Rest], Acc) when is_integer(BaseId)->
    case get_buy_source(?buy_source, [], BaseId) of
        Data = {_, List} when is_list(List) ->
            get_item_priority(Rest, [Data | Acc]);
        _None ->
            %% ?ERR("获取可购买途径失败[Id:~w]", [BaseId]),
            false
    end;
get_item_priority([_ | Rest], Acc) ->
    get_item_priority(Rest, Acc).

%%%===================================================================
%%% Internal functions
%%%===================================================================

get_buy_source([], Acc, BaseId) ->
    {BaseId, lists:usort(Acc)};
get_buy_source([market_gold | Rest], Acc, BaseId) ->
    case market_gold_data:get(BaseId) of
        #market_gold_item_data{} ->
            get_buy_source(Rest, [?item_buy_source_market_gold | Acc], BaseId);
        _ ->
            get_buy_source(Rest, Acc, BaseId)
    end;
get_buy_source([market_silver | Rest], Acc, BaseId) ->
    case market_silver_data:get(BaseId) of
        #market_silver_item_data{} ->
            get_buy_source(Rest, [?item_buy_source_market_silver | Acc], BaseId);
        _ ->
            get_buy_source(Rest, Acc, BaseId)
    end;
get_buy_source([market_gold_invisible | Rest], Acc, BaseId) ->
    case market_gold_data:get_invisible_price(BaseId) of
        Price when is_integer(Price) ->
            get_buy_source(Rest, [?item_buy_source_market_gold | Acc], BaseId);
        _ ->
            get_buy_source(Rest, Acc, BaseId)
    end;
get_buy_source([market_gold_exchange | Rest], Acc, BaseId) ->
    case market_gold_data:get_exchange_item(BaseId) of
        {_, _} ->
            get_buy_source(Rest, [?item_buy_source_market_gold | Acc], BaseId);
        _ ->
            get_buy_source(Rest, Acc, BaseId)
    end;
get_buy_source([_ | Rest], Acc, _BaseId) ->
    get_buy_source(Rest, Acc, _BaseId).

do_query_priority_price([], _Id, _Role) ->
    false;
do_query_priority_price([?item_buy_source_market_gold | Rest], Id, Role) ->
    case market_gold:query_market_price(Id) of
        {ok, MarketPrice} ->
            {ok, MarketPrice};
        false ->
            do_query_priority_price(Rest, Id, Role)
    end;
do_query_priority_price([?item_buy_source_market_silver | Rest], Id, Role) ->
    case market_silver:query_market_price(Id) of
        {ok, MarketPrice} ->
            {ok, MarketPrice};
        false ->
            do_query_priority_price(Rest, Id, Role)
    end;
do_query_priority_price([_H | _Rest], _Id, _Role) ->
    false.
