%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 充值
%%% @end
%%% Created : 25 Jul 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(proto_210).

-export([
		info/0
		,cfg/0
	]
).
-include("protocol.hrl").

info() -> {
		"充值协议"
		,[]
	}.

cfg() ->
	[
     #rpc{
          code = 21000
          , req_desc = "首充礼包信息"
          , req = []
          , reply_desc = "首充礼包信息"
          , reply = [
             {uint32, end_time, "结束时间"}
             ,{array,  tuple,  first_gift, "首充礼包信息", [
                 {uint8, id, "首充礼包Id"}
                 ,{uint8, status, "首充礼包状态，0：不可领取，1：可领取，2：已领取"}
             ]}
         ]
         }
     , #rpc{
            code = 21001
            , req_desc = "领取首充礼包"
            , req = [{uint8,   id,   "礼包id"}]
            , reply_desc = "领取首充礼包"
            , reply = [
                       {uint8, code, "状态码，0：失败，1：成功"}
                       , {string, msg, "附加消息"}
                      ]
           }
     , #rpc{
            code = 21002
            , req_desc = "今日充值次数"
            , req = []
            , reply_desc = "今日充值次数"
            , reply = [{uint16, count, "今日充值次数"}]
           }
     , #rpc{
            code = 21003
            , req_desc = "打开首充面板"
            , req = []
            , reply_desc = "打开首充面板"
            , reply = []
           }
      ,#rpc{
            code = 21004
            , req_desc = "一键试玩"
            , req = []
            , reply_desc = "一键试玩"
            , reply =
                  [{uint8, code, "状态码，0：失败，1：成功"}
                   , {string, msg, "附加信息"}
                  ]
        }
    ,#rpc{
          code = 21005
          , req_desc = "三倍返利信息"
          , req = []
          , reply_desc = "三倍返利信息"
          , reply =
          [
            {uint16, count, "剩余返利次数"}
            , {uint32, gold, "当前累充"}
            , {uint32, next_gold, "下一次获得需累充"}
          ]
    }
    ,#rpc{
          code = 21006
          , req_desc = "每日礼包信息"
          , req = []
          , reply_desc = "每日礼包信息"
          , reply =
          [{array,  tuple,  first_gift, "首充礼包信息", [
              {uint8, id, "礼包Id"}
              ,{uint16, count, "首充礼包已买数量"}
              ]}
          ]
    }
    ,#rpc{
          code = 21007
          , req_desc = "循环礼包信息"
          , req = [
                {uint8, type, "循环类型，周循环1，月循环2"}
            ]
          , reply_desc = "循环礼包信息"
          , reply =
          [
            {uint8, type, "循环类型，周循环1，月循环2"}
            ,{uint32, ref_time, "下次刷新时间"}
            ,{uint32, reg_day, "注册天数"}
            ,{array,  tuple,  first_gift, "循环礼包信息", [
                  {uint32, id, "礼包Id"}
                  ,{uint16, count, "循环礼包已买数量"}
            ]}
          ]
    }
    ,#rpc{
          code = 21008
          ,req_desc = "每日奖励情况"
          ,req = [
          ]
          ,reply = [
              {uint8, status, "状态：0未领取  1已领取"}
          ]
    }
    ,#rpc{
          code = 21009
          ,req_desc = "领取每日奖励"
          ,req = []
          ,reply = [
              {uint8,   code,   "结果(0:失败 1:成功)"}
              ,{string, msg,    "结果信息"}
          ]
    }
    ,#rpc{
          code = 21010
          ,req_desc = "每日首充情况"
          ,req = []
          ,reply = [
              {uint8, status, "状态：0不可领取 1可领取 2已领取"}
              ,{uint32, num, "当前已充值额度"}
          ]
    }
    ,#rpc{
          code = 21011
          ,req_desc = "领取每日首充奖励"
          ,req = []
          ,reply = [
              {uint8,   code,   "结果(0:失败 1:成功)"}
              ,{string, msg,    "结果信息"}
          ]
    }
    , #rpc{
          code = 21012
          , req_desc = "新首充礼包信息"
          , req = []
          , reply_desc = "新首充礼包信息"
          , reply = [
              {uint8, choosen_status, "自选英雄状态"}
              ,{uint8, has_choosen_id, "已选英雄Id"}
              ,{array,  tuple,  first_gift, "首充礼包信息", [
                  {uint8, id, "首充礼包Id"}
                  ,{uint8, status, "首充礼包状态，0：不可领取，1：可领取，2：已领取"}
              ]}
          ]
      }
    , #rpc{
          code = 21013
          , req_desc = "领取新首充礼包"
          , req = [{uint8,   id,   "礼包id"}]
          , reply_desc = "领取新首充礼包"
          , reply = [
              {uint8, code, "状态码，0：失败，1：成功"}
              , {string, msg, "附加消息"}
          ]
      }
    ,#rpc{
          code = 21014
          ,req_desc = "自选英雄"
          ,req = [{uint8, id, "自选英雄ID"}]
          ,reply = [
              {uint8,   code,   "结果(0:失败 1:成功)"}
              ,{string, msg,    "结果信息"}
          ]
    }
    ,#rpc{
        code = 21015
        ,req_desc = "推送开启每日礼包"
        ,req = []
        ,reply = [
            {array,  single,  open_id, "开启每日礼包", [
                {uint16, id, "礼包Id"}
            ]}
        ]
    }
    ,#rpc{
        code = 21016
        ,req_desc = "是否能充值"
        ,req = [{uint32, charge_id, "充值ID"}]
        ,reply = [
            {uint32, charge_id, "充值ID"}
            ,{uint8, status, "是否能充值"}
        ]
    }
    ,#rpc{
          code = 21020
          ,req_desc = "是否能显示代金劵图标"
          ,req = []
          ,reply = [
              {uint8, status, "是否能显示代金劵图标"}
          ]
    }
    ,#rpc{
        code = 21021
        ,req_desc = "是否能显示周循环礼包"
        ,req = []
        ,reply = [
            {uint8, flag, "是否能显示周循环礼包"}
        ]
    }
    ,#rpc{
        code = 21022
        ,req_desc = "礼包商店开启的商城id"
        ,req = []
        ,reply = [
            {array,  single,  open_id, "商城id", [
                {uint16, id, "商城id"}
            ]}
        ]
    }
    ,#rpc{
        code = 21023
        ,log_title = "周月循环0元礼包购买"
        ,req_desc = ""
        ,req = [
            {uint32, package_id, "充值id"}
        ]
        ,reply_desc = "周月循环0元礼包购买"
        ,reply = [
            {uint8, code, "状态码，0：失败，1：成功"}
            , {string, msg, "附加消息"}
        ]
    }
    ,#rpc{
        code = 21024
        ,req_desc = "商业区红点"
        ,req = []
        ,reply = [
            {array,  single,  list, "红点列表", [
                {uint16, id, "id(1：周礼包，2：月礼包，3：触发礼包，4：精灵商店)"}
            ]}
        ]
    }
    ,#rpc{
        code = 21030
        , req_desc = "首充礼包信息"
        , req = []
        , reply_desc = "首充礼包信息"
        , reply = [
            {uint32, end_time, "结束时间"}
            ,{array,  tuple,  first_gift, "首充礼包信息", [
                {uint8, id, "首充礼包Id"}
                ,{uint8, status, "首充礼包状态，0：不可领取，1：可领取，2：已领取"}
            ]}
        ]
    }
        , #rpc{
        code = 21031
        , req_desc = "领取首充礼包"
        , req = [{uint8,   id,   "礼包id"}]
        , reply_desc = "领取首充礼包"
        , reply = [
            {uint8, code, "状态码，0：失败，1：成功"}
            , {string, msg, "附加消息"}
        ]
    }
    ,#rpc{
        code = 21032
        , req_desc = "首充礼包信息"
        , req = []
        , reply_desc = "首充礼包信息"
        , reply = [
            {uint32, end_time, "结束时间"}
            ,{array,  tuple,  first_gift, "首充礼包信息", [
                {uint8, id, "首充礼包Id"}
                ,{uint8, status, "首充礼包状态，0：不可领取，1：可领取，2：已领取"}
            ]}
        ]
    }
    , #rpc{
        code = 21033
        , req_desc = "领取首充礼包"
        , req = [{uint8,   id,   "礼包id"}]
        , reply_desc = "领取首充礼包"
        , reply = [
            {uint8, code, "状态码，0：失败，1：成功"}
            , {string, msg, "附加消息"}
        ]
    }
	].
