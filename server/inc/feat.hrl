%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 成就头文件
%%% @end
%%% Created :  6 May 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-define(feat_ver, 1).                     %% 版本号

-record(m_feat, {
    %% 版本
    ver = ?feat_ver             :: pos_integer()
    %% 已完成的成功(奖励已领取){Id, 领取时间}
    , finish = []                :: [{pos_integer(), pos_integer()}]
    %% 进行中的成功[#quest{}]
    , doing = []                 :: [tuple()]
    %% 过期未完成的
    , overdue = []               :: [pos_integer()]
}).
