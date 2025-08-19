%%%-------------------------------------------------------------------
%%% @author liufenglin <240039421@qq.com>
%%% @doc
%%% 七天排行任务头文件
%%% @end

-define(days_rank_ver, 1).                     %% 版本号

-record(m_days_rank, {
    %% 版本
    ver = ?days_rank_ver             :: pos_integer()
    %% 已完成的成功(奖励已领取){Id, 领取时间}
    , finish = []                :: [{pos_integer(), pos_integer()}]
    %% 进行中的成功[#quest{}]
    , doing = []                 :: [tuple()]
    %% 过期未完成的
    , overdue = []               :: [pos_integer()]
}).
