%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 伙伴召唤协议
%%% @end
%%% Created : 14 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(proto_232).

-export([
		info/0
		,cfg/0
	]
).
-include("protocol.hrl").

info() -> {
		"伙伴召唤协议"
		,["common.hrl"]
	}.

cfg() ->
	[
     #rpc{
          code = 23200
          , req_desc = "请求召唤信息"
          , req = []
          , reply_desc = "返回召唤信息"
          , reply =
              [{array, tuple, recruit_list, "召唤信息", ?p_g_set(recruit_list,
                [{uint16, group_id, "召唤编号"}
                , {array, tuple, draw_list, "召唤次数列表",
                   [{uint8, times, "抽奖次数"}
                   , {array, tuple, kv_list, "附加数据",
                      [{uint32, key, "键"}
                       , {uint32, val, "数字值"}
                       , {string, str_val, "字符串值"}
                      ]}
                   ]}
                ])
               }
              , {uint8, is_share, "是否已经首次分享，0：否；1：是"}
              , {uint8, is_day_share, "今日是否已经分享，0：否；1：是"}
              , {uint16, must_five_num, "初始高抽剩余必出五星次数"}
              ]
         }
     , #rpc{
            code = 23201
           , req_desc = "召唤"
           , req = [{uint16, group_id, "召唤编号"}
                   , {uint8, times, "召唤次数"}
                   , {uint8, recruit_type, "召唤方式，1:免费，2:金币，3:红钻/钻石兑换，4:道具, 5:特殊道具"}
                   ]
           , reply_desc = "召唤"
           , reply =
                [{uint16, group_id, "召唤编号"}
                , {uint8, times, "召唤次数"}
                , {uint32, flag, "特效标识：0老召唤 1活动召唤"}
                , {array, tuple, rewards, "召唤奖励",
                   [{uint32, base_id, "基础id"}
                   , {uint32, num, "数量"}
                   ]
                  }
                , {array, tuple, partner_bids, "召唤伙伴基础id列表",
                   [
                       {uint32, partner_bid, "伙伴基础id"}
                       ,{uint8,   init_star, "星级"}
                   ]
                  }
                , {array, tuple, partner_chips, "召唤伙伴碎片",
                   [{uint32, partner_bid, "伙伴基础id"}
                   , {uint32, chip_bid, "碎片基础Id"}
                   , {uint32, chip_num, "碎片数量"}
                   ]
                  }
                , {uint16, must_five_num, "初始高抽剩余必出五星次数"}
                ]
           }
    , #rpc{
           code = 23202
          , req_desc = "更新召唤通用信息"
          , req = []
          , reply_desc = "更新召唤通用信息"
          , reply =
               [
                {uint16, group_id, "召唤编号"}
               , {uint32, free_cd_end, "免费CD结束时间"}
               , {uint8, free_times, "已使用的免费次数"}
               ]
          }
    , #rpc{
           code = 23203
          , req_desc = "领取召唤分享奖励"
          , req = []
          , reply_desc = {"领取召唤分享奖励[~w][~ts][~w][~w]", [code, msg, is_share, is_day_share]}
          , reply =
               [{uint8, code, "状态码，0:失败，1:成功"}
               , {string, msg, "附加信息"}
               , {uint8, is_share, "是否已经首次分享，0：否；1：是"}
               , {uint8, is_day_share, "今日是否已经分享，0：否；1：是"}
               ]
          }
    , #rpc{
           code = 23204
          , req_desc = "更新单个召唤卡库信息"
          , req = []
          , reply_desc = "更新单个召唤卡库信息"
          , reply =
               [{array, tuple, recruit_group, "单个卡库", ?p_g_get(recruit_list)}]
          }
    , #rpc{
        code = 23210
        , req_desc = "请求召唤福利活动数据"
        , req = []
        , reply_desc = "请求召唤福利活动数据"
        , reply =
            [
                {uint8, fals, "是否活动开启"}
                ,{uint32, end_time, "结束时间戳"}
                ,{array, tuple, rewards, "召唤奖励", [
                    {uint32, id, "奖励id"}
                    , {uint32, num, "当前完成数量"}
                    , {uint8, status, "状态(0:未完成  1:可领取  2:已领取)"}
                    ]
                }
            ]
    }
    , #rpc{
        code = 23211
        , req_desc = "领取召唤福利活动"
        , req = [{uint32, id, "奖励id"}]
        , reply_desc = "领取召唤福利活动"
        , reply =
        [
            {uint8, code, "状态码，0:失败，1:成功"}
            ,{string, msg, "附加信息"}
        ]
    }
    , #rpc{
        code = 23212
        , req_desc = "推送新卡库开启(用于召唤福利红点)"
        , req = []
        , reply_desc = "推送新卡库开启(用于召唤福利红点)"
        , reply =
            []
    }
    , #rpc{
          code = 23213
          , req_desc = "先知殿召唤"
          , req = [{uint16, group_id, "召唤编号"}]
          , reply_desc = "召唤"
          , reply =
              [
                  {uint16, group_id, "召唤编号"}
                  , {array, tuple, rewards, "召唤奖励",
                      [{uint32, base_id, "基础id"}
                          , {uint32, num, "数量"}
                      ]
                  }
              ]
    }
    , #rpc{
          code = 23214
          , req_desc = "置换当前状态"
          , req = []
          , reply_desc = "置换当前状态"
          , reply =
          [
              {uint32,   partner_id,    "伙伴ID, 0时表示当前没有保存的状态"}
              ,{uint32,   new_partner_bid,    "置换后的伙伴Bid "}
              , {array, single, partner_ids, "上阵的伙伴ID",
                  [ {uint32, id, "上阵的伙伴ID"}
                  ]
              }
          ]
    }
    , #rpc{
          code = 23215
          , req_desc = "置换英雄"
          , req = [
              {uint32, partner_id, "需要置换的伙伴ID"}
              ,{uint8, action, "操作类型（0:取消保存；1：置换；2：确认置换）"}
          ]
          , reply_desc = "置换当前状态"
          , reply =
          [
              {uint8, code, "状态码，0:失败，1:成功"}
              ,{string, msg, "附加信息"}
          ]
        }
  , #rpc{
      code = 23216
      , req_desc = "请求活动召唤信息"
      , req = []
      , reply_desc = "返回召唤信息"
      , reply =
          [
              {uint32, camp_id, "活动ID"}
              ,{uint32, free_time, "下次单抽免费时间"}
              ,{uint32, times, "当前已抽次数"}
              ,{uint32, start_time, "开始时间"}
              ,{uint32, end_time, "结束时间"}
              ,{uint32, item_id, "物品ID"}
              ,{uint32, item_num, "物品数量"}
              ,{uint16, must_count, "还有必出次数"}
              ,{array, single, reward_list, "已领奖励列表", [
                    {uint16, id, "序号"}
                ]}
          ]
      }
  , #rpc{
      code = 23217
      , req_desc = "活动召唤"
      , req = [
          {uint8, times, "召唤次数"}
          , {uint8, recruit_type, "召唤方式，1:免费，3:钻石兑换，4:道具"}
      ]
      , reply_desc = "召唤"
      , reply =
      [
          {uint8,  flag,  "0:失败      1:成功"}
          ,{string,  msg, "结果信息"}
      ]
  }
  ,#rpc{
      code = 23218
      ,req_desc = "领取保底礼包（成功推送23216）"
      ,req = []
      ,reply = [
          {uint8,  flag,  "0:失败      1:成功"}
          ,{string,  msg, "结果信息"}
      ]
  }
  ,#rpc{
        code = 23219
        ,req_desc = "英雄试玩"
        ,req = [
            {uint32, bid, "活动BID"}
        ]
        ,reply = [
            {uint8,  flag,  "0:失败      1:成功"}
            ,{string,  msg, "结果信息"}
        ]
  }
  , #rpc{
        code = 23220
        , req_desc = "请求活动召唤信息"
        , req = []
        , reply_desc = "返回召唤信息"
        , reply =
        [
            {uint32, camp_id, "活动ID"}
            ,{uint32, free_time, "下次单抽免费时间"}
            ,{uint32, times, "当前已抽次数"}
            ,{uint32, start_time, "开始时间"}
            ,{uint32, end_time, "结束时间"}
            ,{uint32, item_id, "物品ID"}
            ,{uint32, item_num, "物品数量"}
            ,{uint16, must_count, "还有必出次数"}
            ,{array, single, reward_list, "已领奖励列表", [
            {uint16, id, "序号"}
        ]}
        ]
    }
    , #rpc{
        code = 23221
        , req_desc = "活动召唤"
        , req = [
            {uint8, times, "召唤次数"}
            , {uint8, recruit_type, "召唤方式，1:免费，3:钻石兑换，4:道具"}
        ]
        , reply_desc = "召唤"
        , reply =
        [
            {uint8,  flag,  "0:失败      1:成功"}
            ,{string,  msg, "结果信息"}
        ]
    }
    ,#rpc{
        code = 23222
        ,req_desc = "领取保底礼包（成功推送23220）"
        ,req = []
        ,reply = [
            {uint8,  flag,  "0:失败      1:成功"}
            ,{string,  msg, "结果信息"}
        ]
    }
    , #rpc{
        code = 23230
        , req_desc = "请求许愿英雄自选召唤信息"
        , req = []
        , reply_desc = "返回许愿英雄召唤信息"
        , reply = [
            {uint32, camp_id, "活动ID"}
            ,{uint32, free_time, "下次单抽免费时间"}
            ,{uint32, times, "当前已抽次数"}
            ,{uint32, start_time, "开始时间"}
            ,{uint32, end_time, "结束时间"}
            ,{uint32, item_id, "物品ID"}
            ,{uint32, item_num, "物品数量"}
            ,{uint16, must_count, "还有必出次数"}
            ,{array, single, reward_list, "已领奖励列表", [
                {uint16, id, "序号"}
            ]}
            ,{uint32, lucky_bid, "许愿英雄bid (0:未许愿)"}
        ]
    }
    , #rpc{
        code = 23231
        , req_desc = "许愿英雄活动召唤"
        , req = [
            {uint8, times, "召唤次数"}
            , {uint8, recruit_type, "召唤方式，1:免费，3:钻石兑换，4:道具"}
        ]
        , reply_desc = "召唤"
        , reply = [
            {uint8,  flag,  "0:失败      1:成功"}
            ,{string,  msg, "结果信息"}
        ]
    }
    ,#rpc{
        code = 23232
        ,req_desc = "许愿英雄领取保底礼包（成功推送23230）"
        ,req = [
            {uint32, award_id, "奖励id"}
            ,{uint32, self_award_id, "自选奖励id"}
        ]
        ,reply = [
            {uint8,  flag,  "0:失败      1:成功"}
            ,{string,  msg, "结果信息"}
            ,{uint32, award_id, "奖励id"}
            ,{uint32, self_award_id, "自选奖励id"}
        ]
    }
    ,#rpc{
        code = 23233
        ,req_desc = "设置许愿英雄（成功推送26550）"
        ,req = [
            {uint32, lucky_bid, "许愿英雄bid"}
        ]
        ,reply = [
            {uint8,  flag,  "0:失败      1:成功"}
            ,{string,  msg, "结果信息"}
        ]
    }
    ,#rpc{
        code = 23234
        ,req_desc = "打开先知水晶请求"
        ,req = []
        ,reply = [
            {uint8,  flag,  "0:失败      1:成功"}
            ,{string,  msg, "结果信息"}
        ]
    }
    ,#rpc{
        code = 23235
        ,req_desc = "当日是否打开过先知水晶（用于红点）"
        ,req = []
        ,reply = [
            {uint8,  flag,  "0:失败      1:成功"}
            ,{string,  msg, "结果信息"}
        ]
    }
	].
