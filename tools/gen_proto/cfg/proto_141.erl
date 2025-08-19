%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 签到协议配置文件
%%% @end
%%% Created : 10 May 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(proto_141).
-export([
		info/0
		,cfg/0
	]
).
-include("protocol.hrl").

info() -> {
		"签到协议"
		,["checkin.hrl"]
	}.

cfg() ->
	[
     #rpc{
          code = 14100
          , req_desc = "签到信息"
          , req = []
          , reply_desc = "签到信息"
          , reply =
              [
               {uint8, day, "累计天数"}
               , {uint8, status, "状态，0:未领过，1:已领过普通奖励，2：已领取VIP奖励"}
            ]
         }
     , #rpc{
            code = 14101
            , req_desc = "领取签到奖励"
            , req = []
            , reply_desc = "领取签到奖励"
            , reply =
              [
               {uint8, code, "状态码，0:失败，1:成功"}
               , {string, msg, "附加信息"}
               , {uint8, day, "累计天数"}
               , {uint8, status, "状态，0:未领过，1:已领过普通奖励，2：已领取VIP奖励"}
              ]
           }
     , #rpc{
          code = 14102
          , req_desc = "体力领取信息"
          , req = []
          , reply_desc = "体力领取信息"
          , reply =
              [
               {array, tuple, attr_list, "属性列表", [
                  {uint32, id, "id"}
                 ,{uint8, status, "是否已领取(0:不可领取      1:可领取     2:已领取)"}
              ]}
            ]
         }
     , #rpc{
          code = 14103
          , req_desc = "体力领取"
          , req = [{uint8, id, "id"}]
          , reply_desc = "体力领取"
          , reply =
              [
               {uint8, code, "是否成功"}
               ,{string, msg, "附加信息"}
               ,{uint32, id, "id"}
               ,{uint8, status, "是否已领取(0:不可领取      1:可领取     2:已领取)"}
            ]
         }
     , #rpc{
          code = 14104
          , reply_desc = "推送体力可领取"
          , reply =
              [
            ]
         }
	].
