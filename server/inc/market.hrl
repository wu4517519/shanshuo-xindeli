%%%-------------------------------------------------------------------
%%% @author liwl <Liwl@syg.com>
%%% @copyright (C) 2015, liwl
%%% @doc
%%%   仙市头文件
%%% @end
%%% Created : 16 Apr 2015 by liwl <liwl@syg.com>
%%%-------------------------------------------------------------------
-record(market_price, {
          %% 道具基础Id
          base_id = 0
          %% 价格
          , price = 0
          %% 货币
          , assets = 0
          %% 购买途径
          , source = 0
         }
  ).
